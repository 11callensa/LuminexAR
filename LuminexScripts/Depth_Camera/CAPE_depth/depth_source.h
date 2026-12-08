/*
 * depth_source.h
 *
 * A depth camera feeding cape_tof's plane-detection pipeline. Each camera (Arducam ToF,
 * Intel RealSense R200) implements this, so the pipeline itself is camera-agnostic.
 *
 * Everything here is in the camera's NATIVE orientation; cape_tof applies the 180-degree
 * rotation itself when the camera is mounted upside down.
 */
#pragma once

#include <opencv2/core.hpp>
#include <Eigen/Geometry>

#include <memory>
#include <string>

// Pinhole intrinsics of the depth image in pixels: a pixel (u, v) at depth Z is the 3D point
// ((u - cx) Z / fx, (v - cy) Z / fy, Z). Accurate values are what make plane sizes, and so
// the millimetre dimensions shown in the app, correct.
struct Intrinsics {
    float fx, fy, cx, cy;
};

class DepthSource {
public:
    virtual ~DepthSource() = default;

    virtual int width() const = 0;
    virtual int height() const = 0;
    virtual Intrinsics intrinsics() const = 0;

    // Takes a point in this depth camera's frame (metres; x right, y down, z forward) to the
    // frame planes are reported in: the colour camera the stylus tracker uses, so both
    // data streams share one frame.
    virtual Eigen::Isometry3d depthToOutput() const = 0;

    // Readings beyond this are treated as invalid.
    virtual float maxRangeMm() const = 0;

    // The next frame. depth_mm: CV_32F millimetres, 0 = no reading. confidence: CV_32F
    // per-pixel confidence, or left empty if the camera has none. False if no frame arrived.
    virtual bool read(cv::Mat& depth_mm, cv::Mat& confidence) = 0;
};

// Arducam ToF on the Pi's CSI port: /dev/video<camera_index>, range mode 2000 or 4000 mm.
std::unique_ptr<DepthSource> openArducamSource(int camera_index, int range_mm);

// Intel RealSense R200 over USB, found by its USB interface. Uses the camera's factory
// calibration from calibration_path, or, if empty, from the r200_calibration_<serial>.json
// matching the connected camera in the repo's LuminexScripts/RealSense_R200 folder.
// disparity_shift moves the stereo depth window nearer (0 = the camera's default range).
std::unique_ptr<DepthSource> openR200Source(const std::string& calibration_path, int disparity_shift);
