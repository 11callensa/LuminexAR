/*
 * r200_source.cpp
 *
 * The Intel RealSense R200 as a DepthSource. Intel's current SDK does not support the
 * R200, so its depth stream is read through Linux V4L2 (as LuminexScripts/RealSense_R200
 * does in Python), and its factory calibration comes from the JSON that
 * r200_calibration.py read out of the camera's flash. Depth values are millimetres (the
 * camera's depth-units control is 1000 um).
 */
#include "depth_source.h"

#include <opencv2/videoio.hpp>

#include <fcntl.h>
#include <linux/usb/video.h>
#include <linux/uvcvideo.h>
#include <sys/ioctl.h>
#include <unistd.h>

#include <algorithm>
#include <climits>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <vector>

namespace fs = std::filesystem;

namespace {

const std::string R200_NAME = "Intel RealSense 3D Camera R200";
// All six R200 video nodes share one name and their numbers depend on plug-in order, but
// each stream sits on a fixed USB interface.
const std::string DEPTH_INTERFACE = "1.2";
const std::string INFRARED_INTERFACE = "1.0";  // owns the vendor controls (extension unit)
constexpr int DEPTH_W = 628, DEPTH_H = 469, FPS = 30;
constexpr float MAX_RANGE_MM = 6000.0f;
// Vendor extension unit (librealsense v1's lr_xu) and its projector and depth-window controls.
constexpr uint8_t XU_UNIT = 2, XU_EMITTER = 8, XU_DISPARITY_SHIFT = 19;
constexpr int DISPARITY_SHIFT_MAX = 512;

struct R200Node {
    std::string device;  // /dev/videoN
    fs::path sysfs;      // /sys/class/video4linux/videoN
};

// The R200 node on the given USB interface, or an empty device if not found. Each interface
// has two nodes: the stream itself (sysfs index 0) and its metadata (index 1).
R200Node findNode(const std::string& interface)
{
    std::error_code ec;
    for (const auto& entry : fs::directory_iterator("/sys/class/video4linux", ec)) {
        std::ifstream name_file(entry.path() / "name"), index_file(entry.path() / "index");
        std::string name, index;
        std::getline(name_file, name);
        std::getline(index_file, index);
        if (name.rfind(R200_NAME, 0) != 0 || index != "0") continue;
        std::string usb_interface = fs::canonical(entry.path() / "device", ec).filename().string();
        if (usb_interface.size() > interface.size() &&
            usb_interface.compare(usb_interface.size() - interface.size(), interface.size(), interface) == 0 &&
            usb_interface[usb_interface.size() - interface.size() - 1] == ':')
            return {"/dev/" + entry.path().filename().string(), entry.path()};
    }
    return {};
}

// The camera's serial number digits (USB serial "SN_2381007043" -> "2381007043").
std::string serialOf(const R200Node& node)
{
    std::error_code ec;
    fs::path usb_device = fs::canonical(node.sysfs / "device", ec).parent_path();
    std::ifstream file(usb_device / "serial");
    std::string serial;
    std::getline(file, serial);
    return serial.rfind("SN_", 0) == 0 ? serial.substr(3) : serial;
}

// <repo>/LuminexScripts/RealSense_R200, found from this program's location
// (<repo>/LuminexScripts/Depth_Camera/CAPE_depth/build/cape_tof).
fs::path calibrationDir()
{
    std::error_code ec;
    fs::path exe = fs::read_symlink("/proc/self/exe", ec);
    return exe.parent_path().parent_path().parent_path().parent_path() / "RealSense_R200";
}

// Sets one of the R200's vendor controls through uvcvideo's raw extension-unit access.
bool setVendorControl(const std::string& control_device, uint8_t selector, void* data, uint16_t size)
{
    int fd = ::open(control_device.c_str(), O_RDWR);
    if (fd < 0) return false;
    uvc_xu_control_query query{};
    query.unit = XU_UNIT;
    query.selector = selector;
    query.query = UVC_SET_CUR;
    query.size = size;
    query.data = static_cast<uint8_t*>(data);
    bool ok = ioctl(fd, UVCIOC_CTRL_QUERY, &query) == 0;
    ::close(fd);
    return ok;
}

std::vector<double> readNumbers(const cv::FileNode& node)
{
    std::vector<double> values;
    for (const auto& item : node) values.push_back(double(item));
    return values;
}

class R200Source : public DepthSource {
public:
    bool open(const std::string& calibration_path, int disparity_shift)
    {
        R200Node depth = findNode(DEPTH_INTERFACE);
        R200Node infrared = findNode(INFRARED_INTERFACE);
        if (depth.device.empty() || infrared.device.empty()) {
            std::cerr << "RealSense R200 not found (is it plugged into a USB 3 port?)\n";
            return false;
        }

        std::string path = calibration_path;
        if (path.empty()) path = (calibrationDir() / ("r200_calibration_" + serialOf(depth) + ".json")).string();
        if (!loadCalibration(path)) return false;

        // The projector gives stereo matching texture on plain surfaces such as walls. Intel's
        // SDK switched it on for depth; raw V4L2 streaming leaves it as it was.
        uint8_t emitter_on = 1;
        if (!setVendorControl(infrared.device, XU_EMITTER, &emitter_on, sizeof(emitter_on)))
            std::cerr << "Warning: could not switch the R200 projector on; plain surfaces may have no depth.\n";
        uint32_t shift = uint32_t(std::clamp(disparity_shift, 0, DISPARITY_SHIFT_MAX));
        if (!setVendorControl(infrared.device, XU_DISPARITY_SHIFT, &shift, sizeof(shift)))
            std::cerr << "Warning: could not set the R200 disparity shift.\n";
        else
            std::cout << "R200 disparity shift " << shift << "\n";

        // Z16 depth arrives as raw bytes: OpenCV cannot convert it to colour.
        capture_.open(depth.device, cv::CAP_V4L2);
        capture_.set(cv::CAP_PROP_FOURCC, cv::VideoWriter::fourcc('Z', '1', '6', ' '));
        capture_.set(cv::CAP_PROP_FRAME_WIDTH, DEPTH_W);
        capture_.set(cv::CAP_PROP_FRAME_HEIGHT, DEPTH_H);
        capture_.set(cv::CAP_PROP_FPS, FPS);
        capture_.set(cv::CAP_PROP_CONVERT_RGB, 0);
        if (!capture_.isOpened()) {
            std::cerr << "Could not open R200 depth stream " << depth.device << "\n";
            return false;
        }
        std::cout << "RealSense R200 depth " << depth.device << ", calibration " << path << "\n";
        return true;
    }

    int width() const override { return DEPTH_W; }
    int height() const override { return DEPTH_H; }
    Intrinsics intrinsics() const override { return in_; }
    float maxRangeMm() const override { return MAX_RANGE_MM; }
    Eigen::Isometry3d depthToOutput() const override { return depth_to_colour_; }

    bool read(cv::Mat& depth_mm, cv::Mat& confidence) override
    {
        cv::Mat raw;
        if (!capture_.read(raw) || raw.total() * raw.elemSize() != size_t(DEPTH_W) * DEPTH_H * 2) return false;
        cv::Mat z16(DEPTH_H, DEPTH_W, CV_16U, raw.data);
        z16.convertTo(depth_mm, CV_32F);
        depth_mm.setTo(0, z16 == 65535);  // the camera's "no reading" marker
        confidence.release();             // the R200 has no confidence image
        return true;
    }

private:
    // Factory calibration written by r200_calibration.py: depth intrinsics, and the
    // depth-to-colour transform (verified against the live overlay on the real camera).
    bool loadCalibration(const std::string& path)
    {
        cv::FileStorage file(path, cv::FileStorage::READ | cv::FileStorage::FORMAT_JSON);
        if (!file.isOpened()) {
            std::cerr << "Could not read R200 calibration " << path << "\n";
            return false;
        }
        cv::FileNode depth = file["depth_628x469"];
        in_ = {float(double(depth["fx"])), float(double(depth["fy"])),
               float(double(depth["ppx"])), float(double(depth["ppy"]))};
        std::vector<double> r = readNumbers(file["depth_to_colour"]["rotation_row_major"]);
        std::vector<double> t = readNumbers(file["depth_to_colour"]["translation_m"]);
        if (in_.fx <= 0 || r.size() != 9 || t.size() != 3) {
            std::cerr << "Incomplete R200 calibration in " << path << "\n";
            return false;
        }
        depth_to_colour_.linear() << r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8];
        depth_to_colour_.translation() = Eigen::Vector3d(t[0], t[1], t[2]);
        std::cout << "R200 factory intrinsics fx=" << in_.fx << " fy=" << in_.fy << " cx=" << in_.cx
                  << " cy=" << in_.cy << ", depth-to-colour offset (m) " << depth_to_colour_.translation().transpose()
                  << "\n";
        return true;
    }

    cv::VideoCapture capture_;
    Intrinsics in_{};
    Eigen::Isometry3d depth_to_colour_ = Eigen::Isometry3d::Identity();
};

}  // namespace

std::unique_ptr<DepthSource> openR200Source(const std::string& calibration_path, int disparity_shift)
{
    auto source = std::make_unique<R200Source>();
    if (!source->open(calibration_path, disparity_shift)) return nullptr;
    return source;
}
