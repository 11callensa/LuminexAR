"""Which camera setup this branch uses, and how to find each camera by identity.

Linux numbers video devices in the order they appear, so /dev/videoN numbers change with
plug-in order; cameras are found by name, USB id or USB interface instead. The settings
live in cameras.json: "depth_camera" is "arducam" (Arducam ToF + 8MP USB RGB camera) or
"r200" (Intel RealSense R200, colour and depth in one module).
"""

import json
from dataclasses import dataclass
from pathlib import Path

import numpy as np

_CAMERAS: dict = json.loads(Path(__file__).with_name("cameras.json").read_text())

REPO_ROOT = Path(__file__).resolve().parent.parent
V4L_BY_ID = Path("/dev/v4l/by-id")
V4L_SYSFS = Path("/sys/class/video4linux")

RGB_INTRINSICS = REPO_ROOT / "LuminexScripts/Camera_Tools/rgb_camera_instrinsics.json"
R200_CALIBRATION_DIR = REPO_ROOT / "LuminexScripts/RealSense_R200"
R200_NAME = "Intel RealSense 3D Camera R200"
# All six R200 video nodes share one name, but each stream sits on a fixed USB interface.
R200_INTERFACES = {"infrared": "1.0", "depth": "1.2", "colour": "1.4"}


def depth_camera() -> str:
    """The camera setup this branch uses: "arducam" or "r200"."""
    return _CAMERAS.get("depth_camera", "arducam")


def rgb_camera_path() -> str:
    """Stable path to the USB RGB camera (udev's by-id link), whatever videoN it got."""
    return str(V4L_BY_ID / _CAMERAS["rgb_camera_by_id"])


def depth_camera_index() -> int:
    """videoN number of the ToF camera's main CSI channel, for ArducamCamera.open()."""
    name = _CAMERAS["depth_camera_node_name"]
    matches = [
        int(node.name.removeprefix("video"))
        for node in V4L_SYSFS.glob("video*")
        if (node / "name").read_text().strip() == name
    ]
    if not matches:
        raise RuntimeError(f"No video device named {name!r}; is the depth camera connected?")
    return min(matches)


def r200_devices() -> dict[str, str]:
    """Maps the R200's "infrared", "depth" and "colour" streams to their /dev/videoN paths."""
    devices: dict[str, str] = {}
    for node in V4L_SYSFS.glob("video*"):
        if not (node / "name").read_text().startswith(R200_NAME):
            continue
        # Each interface has two nodes: the stream (sysfs index 0) and its metadata (index 1).
        if (node / "index").read_text().strip() != "0":
            continue
        interface = (node / "device").resolve().name.rsplit(":", 1)[-1]
        for stream, stream_interface in R200_INTERFACES.items():
            if interface == stream_interface:
                devices[stream] = f"/dev/{node.name}"
    missing = set(R200_INTERFACES) - set(devices)
    if missing:
        raise RuntimeError(f"R200 {', '.join(sorted(missing))} stream not found; is the camera plugged in?")
    return devices


def r200_calibration() -> dict:
    """The connected R200's factory calibration (r200_calibration_<serial>.json in the repo)."""
    depth = r200_devices()["depth"]
    usb_device = (V4L_SYSFS / Path(depth).name / "device").resolve().parent
    serial = (usb_device / "serial").read_text().strip().removeprefix("SN_")
    return json.loads((R200_CALIBRATION_DIR / f"r200_calibration_{serial}.json").read_text())


@dataclass
class StylusCamera:
    """The colour camera the stylus tracker reads, with its lens intrinsics."""
    device: str
    fourcc: str | None
    camera_matrix: np.ndarray
    dist_coeffs: np.ndarray
    upside_down: bool


def stylus_camera() -> StylusCamera:
    """The R200's colour camera with its factory intrinsics (mounted upside down), or the
    8MP USB RGB camera with its own checkerboard calibration (mounted upright)."""
    if depth_camera() == "r200":
        colour = r200_calibration()["colour_640x480"]
        matrix = np.array([[colour["fx"], 0, colour["ppx"]], [0, colour["fy"], colour["ppy"]], [0, 0, 1]],
                          dtype=np.float32)
        return StylusCamera(r200_devices()["colour"], "YUYV", matrix,
                            np.array(colour["coeffs"], dtype=np.float32), upside_down=True)
    calibration = json.loads(RGB_INTRINSICS.read_text())
    return StylusCamera(rgb_camera_path(), None, np.array(calibration["camera_matrix"], dtype=np.float32),
                        np.array(calibration["dist_coeffs"], dtype=np.float32).ravel(), upside_down=False)
