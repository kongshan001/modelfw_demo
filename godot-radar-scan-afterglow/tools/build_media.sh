#!/usr/bin/env bash
# 重新生成 10 秒演示：逐帧 1920×1080 / 30fps → H.264 MP4 + 轻量 GIF。
set -euo pipefail
cd "$(dirname "$0")/.."

godot --path . -s tools/capture_radar_scan.gd

ffmpeg -hide_banner -loglevel error -y \
  -framerate 30 -i /tmp/radar_scan_frames/frame_%04d.png \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart \
  docs/radar_scan_10s.mp4

ffmpeg -hide_banner -loglevel error -y -i docs/radar_scan_10s.mp4 \
  -vf "fps=12,scale=800:-1:flags=lanczos,palettegen=max_colors=160:stats_mode=diff" \
  /tmp/radar_scan_palette.png
ffmpeg -hide_banner -loglevel error -y -i docs/radar_scan_10s.mp4 \
  -i /tmp/radar_scan_palette.png \
  -lavfi "fps=12,scale=800:-1:flags=lanczos [x]; [x][1:v] paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle" \
  docs/radar_scan_10s.gif

ls -lh docs/radar_scan_10s.mp4 docs/radar_scan_10s.gif
echo "RADAR_SCAN_MEDIA_OK"
