#!/usr/bin/env bash
# 重新生成 10 秒演示：Movie Maker 固定 30fps / 1280×720 → H.264 MP4 + 轻量 GIF。
set -euo pipefail
cd "$(dirname "$0")/.."

rm -rf /tmp/voxel_topdown_movie
mkdir -p /tmp/voxel_topdown_movie

godot --path . --resolution 1280x720 \
  --write-movie /tmp/voxel_topdown_movie/frame.png \
  --fixed-fps 30 --quit-after 305 res://scenes/demo.tscn

ffmpeg -hide_banner -loglevel error -y \
  -framerate 30 -pattern_type glob -i '/tmp/voxel_topdown_movie/*.png' -frames:v 300 \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart \
  docs/voxel_topdown_10s.mp4

ffmpeg -hide_banner -loglevel error -y -i docs/voxel_topdown_10s.mp4 \
  -vf "fps=10,scale=640:-1:flags=lanczos,palettegen=max_colors=128:stats_mode=diff" \
  /tmp/voxel_topdown_palette.png
ffmpeg -hide_banner -loglevel error -y -i docs/voxel_topdown_10s.mp4 \
  -i /tmp/voxel_topdown_palette.png \
  -lavfi "fps=10,scale=640:-1:flags=lanczos [x]; [x][1:v] paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle" \
  docs/voxel_topdown_10s.gif

ls -lh docs/voxel_topdown_10s.mp4 docs/voxel_topdown_10s.gif
echo "VOXEL_TOPDOWN_MEDIA_OK"
