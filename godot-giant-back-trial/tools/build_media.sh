#!/usr/bin/env bash
# AVI（Godot Movie Maker，--fixed-fps 30 -- --autoplay）→ 12s MP4 + 12s GIF（GIF ≤8MB）。
# 用法：bash tools/build_media.sh /tmp/giant_back.avi
set -euo pipefail
cd "$(dirname "$0")/.."
AVI="${1:-/tmp/giant_back.avi}"
if [[ ! -f "$AVI" ]]; then
  echo "missing input: $AVI" >&2
  exit 1
fi
mkdir -p media
ffmpeg -y -hide_banner -loglevel error -i "$AVI" -t 12 \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart \
  media/giant-back-trial-12s.mp4
ffmpeg -y -hide_banner -loglevel error -i media/giant-back-trial-12s.mp4 \
  -vf "fps=8,scale=600:-1:flags=lanczos,palettegen=stats_mode=diff:max_colors=96" /tmp/gb_palette.png
ffmpeg -y -hide_banner -loglevel error -i media/giant-back-trial-12s.mp4 -i /tmp/gb_palette.png \
  -lavfi "fps=8,scale=600:-1:flags=lanczos[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=3" \
  media/giant-back-trial-12s.gif
ls -lh media/giant-back-trial-12s.mp4 media/giant-back-trial-12s.gif
ffprobe -v error -show_entries format=duration,size -of default=nw=1 media/giant-back-trial-12s.mp4
ffprobe -v error -show_entries format=duration,size -of default=nw=1 media/giant-back-trial-12s.gif
echo "MEDIA_OK"
