#!/usr/bin/env bash
# AVI（Godot Movie Maker）→ 10s MP4 + 10s GIF（GIF ≤8MB）。
# 用法：bash tools/build_media.sh /tmp/llighting.avi
set -euo pipefail
cd "$(dirname "$0")/.."
AVI="${1:-/tmp/llighting.avi}"
if [[ ! -f "$AVI" ]]; then
  echo "missing input: $AVI" >&2
  exit 1
fi
mkdir -p media
ffmpeg -y -hide_banner -loglevel error -i "$AVI" -t 10 \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart \
  media/lighting-layers-godot-10s.mp4
ffmpeg -y -hide_banner -loglevel error -i media/lighting-layers-godot-10s.mp4 \
  -vf "fps=10,scale=760:-1:flags=lanczos,palettegen=stats_mode=diff:max_colors=160" /tmp/ll_palette.png
ffmpeg -y -hide_banner -loglevel error -i media/lighting-layers-godot-10s.mp4 -i /tmp/ll_palette.png \
  -lavfi "fps=10,scale=760:-1:flags=lanczos[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=3" \
  media/lighting-layers-godot-10s.gif
ls -lh media/lighting-layers-godot-10s.mp4 media/lighting-layers-godot-10s.gif
ffprobe -v error -show_entries format=duration,size -of default=nw=1 \
  media/lighting-layers-godot-10s.mp4 media/lighting-layers-godot-10s.gif 2>/dev/null || true
echo "MEDIA_OK"
