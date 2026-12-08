/*
 * arducam_source.cpp
 *
 * The Arducam ToF camera as a DepthSource (moved out of cape_tof.cpp unchanged in
 * behaviour): intrinsics come from the camera, with an approximation as a fallback.
 */
#include "depth_source.h"

#include "ArducamTOFCamera.hpp"

#include <cmath>
#include <iostream>

using namespace Arducam;

namespace {

// The ToF camera sits 14.5 mm ABOVE the RGB camera used for stylus tracking, same
// horizontal position, no depth offset. As a translation in the ToF camera's native
// (upside-down) frame: the RGB camera is at -14.5 mm in native y, so points move +14.5 mm.
constexpr double TOF_TO_RGB_NATIVE_M[3] = {0.0, 0.0145, 0.0};

// The SDK reports intrinsics multiplied by 100.
bool readIntrinsic(ArducamTOFCamera& tof, Control c, float& out)
{
    int v = 0;
    if (tof.getControl(c, &v) != 0 || v <= 0) return false;
    out = v / 100.0f;
    return true;
}

class ArducamSource : public DepthSource {
public:
    ~ArducamSource() override
    {
        if (started_) tof_.stop();
        if (opened_) tof_.close();
    }

    bool open(int camera_index, int range_mm)
    {
        std::cout << "Opening ToF camera at /dev/video" << camera_index << "\n";
        if (tof_.open(Connection::CSI, camera_index)) { std::cerr << "Failed to open camera\n"; return false; }
        opened_ = true;
        if (tof_.start(FrameType::DEPTH_FRAME)) { std::cerr << "Failed to start camera\n"; return false; }
        started_ = true;
        tof_.setControl(Control::RANGE, range_mm);
        range_mm_ = range_mm;
        tof_.getControl(Control::RANGE, &range_mm_);

        auto info = tof_.getCameraInfo();
        w_ = info.width;
        h_ = info.height;
        if (!(readIntrinsic(tof_, Control::INTRINSIC_FX, in_.fx) && readIntrinsic(tof_, Control::INTRINSIC_FY, in_.fy) &&
              readIntrinsic(tof_, Control::INTRINSIC_CX, in_.cx) && readIntrinsic(tof_, Control::INTRINSIC_CY, in_.cy))) {
            float diag = std::sqrt(float(w_ * w_ + h_ * h_));
            in_.fx = in_.fy = (diag / 2.0f) / std::tan(35.0f * float(M_PI) / 180.0f);  // ~70 deg diagonal FOV
            in_.cx = w_ / 2.0f;
            in_.cy = h_ / 2.0f;
            std::cerr << "Warning: could not read intrinsics from the camera, using an approximation.\n";
        }
        std::cout << "Arducam ToF, range " << range_mm_ << " mm\n";
        return true;
    }

    int width() const override { return w_; }
    int height() const override { return h_; }
    Intrinsics intrinsics() const override { return in_; }
    float maxRangeMm() const override { return float(range_mm_); }

    Eigen::Isometry3d depthToOutput() const override
    {
        Eigen::Isometry3d t = Eigen::Isometry3d::Identity();
        t.translation() = Eigen::Vector3d(TOF_TO_RGB_NATIVE_M[0], TOF_TO_RGB_NATIVE_M[1], TOF_TO_RGB_NATIVE_M[2]);
        return t;
    }

    bool read(cv::Mat& depth_mm, cv::Mat& confidence) override
    {
        ArducamFrameBuffer* frame = tof_.requestFrame(200);
        if (frame == nullptr) return false;
        FrameFormat fmt;
        frame->getFormat(FrameType::DEPTH_FRAME, fmt);
        if (fmt.width != w_ || fmt.height != h_) {
            std::cerr << "Unexpected frame size " << fmt.width << "x" << fmt.height << "\n";
            tof_.releaseFrame(frame);
            return false;
        }
        cv::Mat d_in(h_, w_, CV_32F, frame->getData(FrameType::DEPTH_FRAME));
        cv::Mat c_in(h_, w_, CV_32F, frame->getData(FrameType::CONFIDENCE_FRAME));

        if (unit_scale_ == 0.0f) {  // the SDK may report metres or millimetres: detect once
            cv::Mat valid = d_in > 0;
            if (cv::countNonZero(valid) <= w_ * h_ / 10) {
                tof_.releaseFrame(frame);
                return false;
            }
            unit_scale_ = cv::mean(d_in, valid)[0] < 20.0 ? 1000.0f : 1.0f;
            std::cout << "Depth units: " << (unit_scale_ == 1.0f ? "mm" : "metres (converting to mm)") << "\n";
        }
        d_in.convertTo(depth_mm, CV_32F, unit_scale_);
        c_in.copyTo(confidence);
        tof_.releaseFrame(frame);
        return true;
    }

private:
    ArducamTOFCamera tof_;
    bool opened_ = false, started_ = false;
    int w_ = 0, h_ = 0, range_mm_ = 4000;
    Intrinsics in_{};
    float unit_scale_ = 0.0f;  // 1 if the SDK gives mm, 1000 if metres
};

}  // namespace

std::unique_ptr<DepthSource> openArducamSource(int camera_index, int range_mm)
{
    auto source = std::make_unique<ArducamSource>();
    if (!source->open(camera_index, range_mm)) return nullptr;
    return source;
}
