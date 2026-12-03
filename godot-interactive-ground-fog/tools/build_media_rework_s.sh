#!/usr/bin/env bash
# T-20261203-002 S 档媒体：1280×720 / 30fps → 5s H.264 MP4 + 轻量 GIF。
set -euo pipefail
cd "$(dirname "$0")/.."

godot --path . --resolution 1280x720 -s tools/capture_rework_s.gd

ffmpeg -hide_banner -loglevel error -y \
  -framerate 30 -i /tmp/rework_s_frames/frame_%04d.png \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart \
  docs/rework-S/ground_fog_reworkS_5s.mp4

# 12fps / 600px / 96 色：暗地亮雾的大尺度结构，保持 ≤8MB。
ffmpeg -hide_banner -loglevel error -y -i docs/rework-S/ground_fog_reworkS_5s.mp4 \
  -vf "fps=12,scale=600:-1:flags=lanczos,palettegen=max_colors=96:stats_mode=diff" \
  /tmp/rework_s_palette.png
ffmpeg -hide_banner -loglevel error -y -i docs/rework-S/ground_fog_reworkS_5s.mp4 \
  -i /tmp/rework_s_palette.png \
  -lavfi "fps=12,scale=600:-1:flags=lanczos [x]; [x][1:v] paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle" \
  docs/rework-S/ground_fog_reworkS_5s.gif

python3 docs/rework-S/engineer/measure_render_s.py >/tmp/rework_s_measure.log
tail -n 5 /tmp/rework_s_measure.log
ls -lh docs/rework-S/ground_fog_reworkS_5s.mp4 docs/rework-S/ground_fog_reworkS_5s.gif
echo "REWORK_S_MEDIA_OK"
