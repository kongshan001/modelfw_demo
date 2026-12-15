#!/usr/bin/env bash
# AVI（Godot Movie Maker 30fps）→ 15s MP4 + GIF（≤8MB）。
# 用法：bash tools/build_media.sh /tmp/mecha_demo.avi
set -euo pipefail
cd "$(dirname "$0")/.."
AVI="${1:-/tmp/mecha_demo.avi}"
if [[ ! -f "$AVI" ]]; then
  echo "missing input: $AVI" >&2
  exit 1
fi
mkdir -p media
ffmpeg -y -hide_banner -loglevel error -i "$AVI" -an -t 15 \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart \
  media/mecha-infinite-demo.mp4
ffmpeg -y -hide_banner -loglevel error -i media/mecha-infinite-demo.mp4 \
  -vf "fps=8,scale=640:-1:flags=lanczos,palettegen=stats_mode=diff:max_colors=96" /tmp/mecha_palette.png
ffmpeg -y -hide_banner -loglevel error -i media/mecha-infinite-demo.mp4 -i /tmp/mecha_palette.png \
  -lavfi "fps=8,scale=640:-1:flags=lanczos[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=3" \
  media/mecha-infinite-demo.gif
ls -lh media/mecha-infinite-demo.mp4 media/mecha-infinite-demo.gif
ffprobe -v error -show_entries format=duration,size -of default=nw=1 media/mecha-infinite-demo.mp4
echo "MEDIA_OK"
