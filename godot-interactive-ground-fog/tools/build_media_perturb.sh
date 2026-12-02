#!/usr/bin/env bash
# 重新生成随机扰动演示：1280×720 / 30fps → H.264 MP4 + 轻量 GIF。
set -euo pipefail
cd "$(dirname "$0")/.."

godot --path . --resolution 1280x720 -s tools/capture_perturb.gd

ffmpeg -hide_banner -loglevel error -y \
  -framerate 30 -i /tmp/ground_fog_perturb_frames/frame_%04d.png \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart \
  docs/ground_fog_perturb_10s.mp4

# 高调乳白雾 + 扰动场：9fps / 600px / 80 色保持 ≤8MB。
ffmpeg -hide_banner -loglevel error -y -i docs/ground_fog_perturb_10s.mp4 \
  -vf "fps=9,scale=600:-1:flags=lanczos,palettegen=max_colors=80:stats_mode=diff" \
  /tmp/ground_fog_perturb_palette.png
ffmpeg -hide_banner -loglevel error -y -i docs/ground_fog_perturb_10s.mp4 \
  -i /tmp/ground_fog_perturb_palette.png \
  -lavfi "fps=9,scale=600:-1:flags=lanczos [x]; [x][1:v] paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle" \
  docs/ground_fog_perturb_10s.gif

ls -lh docs/ground_fog_perturb_10s.mp4 docs/ground_fog_perturb_10s.gif
echo "GROUND_FOG_PERTURB_MEDIA_OK"
