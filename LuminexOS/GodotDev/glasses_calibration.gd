class_name GlassesCalibration
extends RefCounted

## How the glasses' RGB camera and displays relate to the wearer's eyes. Planes are moved
## into world space through camera_to_head(), and the eye cameras use eye_fov; these are
## tuned in Luminex Arducam Calibrate. The stylus is drawn with its own settings instead
## (StylusViewSettings). Saved on the Pi under user://, so deploys never overwrite it. The
## defaults are the measured starting point for a fresh install.

## Per camera (see Cameras.user_file): the Arducam and the R200 sit in different places, so
## each keeps its own alignment.
static func save_path() -> String:
	return Cameras.user_file("glasses_calibration")

## Vertical field of view of each eye, degrees. Air 2 Pro: 46 deg diagonal at 16:9.
var eye_fov: float = 23.5
## Angles of the camera relative to the line of sight, degrees.
var yaw: float = 0.0
var pitch: float = 0.0
var roll: float = 0.0
## RGB camera position relative to the midpoint between the eyes, metres, in Godot axes
## (x right, y up, z backwards). Measured: centred, ~30 mm above, ~20 mm in front.
var camera_offset := Vector3(0.0, 0.03, -0.02)
## R200 only: shifts the camera's stereo depth window nearer (0 = the camera's default,
## about 0.6 m to beyond 4 m). Passed to CAPE at launch.
var disparity_shift: int = 0


## Transform from the RGB camera's frame (Godot axes) to the head frame.
func camera_to_head() -> Transform3D:
	var angles := Vector3(deg_to_rad(pitch), deg_to_rad(yaw), deg_to_rad(roll))
	return Transform3D(Basis.from_euler(angles), camera_offset)


func save() -> bool:
	var file := FileAccess.open(save_path(), FileAccess.WRITE)
	if file == null:
		push_error("Could not save calibration to " + save_path())
		return false
	file.store_string(JSON.stringify({
		"eye_fov": eye_fov, "yaw": yaw, "pitch": pitch, "roll": roll, "disparity_shift": disparity_shift,
		"camera_offset": [camera_offset.x, camera_offset.y, camera_offset.z],
	}, "  "))
	print("Calibration saved to ", ProjectSettings.globalize_path(save_path()))
	return true


## The saved calibration, or the defaults if none has been saved yet.
static func load_or_default() -> GlassesCalibration:
	var calibration := GlassesCalibration.new()
	if not FileAccess.file_exists(save_path()):
		print("No saved calibration at ", save_path(), "; using defaults")
		_seed_eye_fov(calibration)
		return calibration

	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path()))
	if not data is Dictionary:
		push_error("Unreadable calibration file " + save_path() + "; using defaults")
		return calibration

	calibration.eye_fov = data.get("eye_fov", calibration.eye_fov)
	calibration.yaw = data.get("yaw", calibration.yaw)
	calibration.pitch = data.get("pitch", calibration.pitch)
	calibration.roll = data.get("roll", calibration.roll)
	calibration.disparity_shift = int(data.get("disparity_shift", calibration.disparity_shift))
	var offset: Array = data.get("camera_offset", [])
	if offset.size() == 3:
		calibration.camera_offset = Vector3(offset[0], offset[1], offset[2])
	print("Loaded calibration from ", ProjectSettings.globalize_path(save_path()))
	return calibration


# The eye FOV belongs to the glasses, not the camera, so a new camera's calibration starts
# from the Arducam's tuned value when one exists.
static func _seed_eye_fov(calibration: GlassesCalibration) -> void:
	var arducam_path := "user://glasses_calibration.json"
	if save_path() == arducam_path or not FileAccess.file_exists(arducam_path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(arducam_path))
	if data is Dictionary and data.has("eye_fov"):
		calibration.eye_fov = data["eye_fov"]
		print("Starting eye FOV from the Arducam calibration: ", calibration.eye_fov)
