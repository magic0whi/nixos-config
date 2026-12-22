# Video tools for the camera streams. Hardware H.264/HEVC decoding goes through the
# in-tree `wave5` V4L2 M2M decoder (`/dev/video*`, "C&M Wave5 VPU decoder"):
# `h264_v4l2m2m`/`hevc_v4l2m2m` in FFmpeg, `v4l2h264dec`/`v4l2h265dec` in GStreamer
{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    ffmpeg-headless
    v4l-utils # `v4l2-ctl`
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good # `v4l2*dec`, RTSP, `rtph26*depay`
    gst_all_1.gst-plugins-bad # `h264parse`/`h265parse`, `fpsdisplaysink`
  ];
}
