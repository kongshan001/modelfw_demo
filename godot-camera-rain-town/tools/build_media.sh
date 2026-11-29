#!/usr/bin/env bash
# 重新生成 docs/camera_rain_10s.mp4 与 docs/camera_rain_10s.gif。
set -euo pipefail
cd "$(dirname "$0")/.."

godot --path . --fixed-fps 30 -s tools/video_camera_rain.gd

ffmpeg -y -framerate 30 -i /tmp/camera_rain_frames/frame_%03d.png \
  -c:v libx264 -pix_fmt yuv420p -crf 20 -preset medium -movflags +faststart \
  docs/camera_rain_10s.mp4

ffmpeg -y -framerate 30 -i /tmp/camera_rain_frames/frame_%03d.png \
  -filter_complex "fps=12,scale=640:-1:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=64[p];[s1][p]paletteuse=dither=bayer:bayer_scale=3" \
  docs/camera_rain_10s.gif

ls -lh docs/camera_rain_10s.mp4 docs/camera_rain_10s.gif
