#!/usr/bin/env bash
# 10 秒演示：Godot 30fps 帧采集（1920×1080）→ H.264 MP4 + 轻量 GIF。
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p docs/shots
godot --path . --fixed-fps 30 -s tools/capture_marble_race.gd

ffmpeg -hide_banner -loglevel error -y \
  -framerate 30 -i /tmp/marble_race_frames/frame_%04d.jpg -frames:v 300 \
  -c:v libx264 -preset medium -crf 21 -pix_fmt yuv420p -movflags +faststart \
  docs/shots/marble_race_10s.mp4

ffmpeg -hide_banner -loglevel error -y -i docs/shots/marble_race_10s.mp4 \
  -vf "fps=10,scale=800:-1:flags=lanczos,palettegen=max_colors=128:stats_mode=diff" \
  /tmp/marble_race_palette.png
ffmpeg -hide_banner -loglevel error -y -i docs/shots/marble_race_10s.mp4 \
  -i /tmp/marble_race_palette.png \
  -lavfi "fps=10,scale=800:-1:flags=lanczos [x]; [x][1:v] paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle" \
  docs/shots/marble_race_10s.gif

ls -lh docs/shots/marble_race_10s.mp4 docs/shots/marble_race_10s.gif
echo "MARBLE_RACE_MEDIA_OK"
