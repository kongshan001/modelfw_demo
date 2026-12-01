#!/usr/bin/env bash
# 10 秒演示：Godot 30fps 帧采集（1280×720）→ H.264 MP4 + 轻量 GIF。
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p media
godot --path . --fixed-fps 30 -s tools/capture_launch.gd

ffmpeg -hide_banner -loglevel error -y \
  -framerate 30 -i /tmp/lantern_frames/frame_%04d.jpg -frames:v 300 \
  -c:v libx264 -preset medium -crf 21 -pix_fmt yuv420p -movflags +faststart \
  media/lantern_bay_10s.mp4

ffmpeg -hide_banner -loglevel error -y -i media/lantern_bay_10s.mp4 \
  -vf "fps=10,scale=800:-1:flags=lanczos,palettegen=max_colors=128:stats_mode=diff" \
  /tmp/lantern_palette.png
ffmpeg -hide_banner -loglevel error -y -i media/lantern_bay_10s.mp4 \
  -i /tmp/lantern_palette.png \
  -lavfi "fps=10,scale=800:-1:flags=lanczos [x]; [x][1:v] paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle" \
  media/lantern_bay_10s.gif

ls -lh media/lantern_bay_10s.mp4 media/lantern_bay_10s.gif
echo "LANTERN_BAY_MEDIA_OK"
