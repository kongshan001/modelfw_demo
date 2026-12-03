#!/usr/bin/env bash
# 重新生成 media/water_reflection_lab.mp4 与 .gif（10s，30fps 抓帧）。
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p media
godot --path . --fixed-fps 30 -s tools/capture_water_reflection.gd

ffmpeg -y -framerate 30 -i /tmp/wr_frames/frame_%03d.png \
  -c:v libx264 -pix_fmt yuv420p -crf 20 -preset medium -movflags +faststart \
  media/water_reflection_lab.mp4

ffmpeg -y -framerate 30 -i /tmp/wr_frames/frame_%03d.png \
  -filter_complex "fps=15,scale=800:-1:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=96[p];[s1][p]paletteuse=dither=bayer:bayer_scale=3" \
  media/water_reflection_lab.gif

ls -lh media/water_reflection_lab.mp4 media/water_reflection_lab.gif
