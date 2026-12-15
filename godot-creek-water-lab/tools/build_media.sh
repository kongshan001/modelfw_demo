#!/usr/bin/env bash
# AVI（Godot Movie Maker，--fixed-fps 30 -- --autoplay）→ 14.5s MP4 + 14.5s GIF。
# 用法：bash tools/build_media.sh /tmp/creek_water.avi
set -euo pipefail
cd "$(dirname "$0")/.."
AVI="${1:-/tmp/creek_water.avi}"
if [[ ! -f "$AVI" ]]; then
  echo "missing input: $AVI" >&2
  exit 1
fi
mkdir -p media
ffmpeg -y -hide_banner -loglevel error -i "$AVI" -t 14.5 \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart \
  media/creek-water-godot-14s.mp4
ffmpeg -y -hide_banner -loglevel error -i media/creek-water-godot-14s.mp4 \
  -vf "fps=10,scale=680:-1:flags=lanczos,palettegen=stats_mode=diff:max_colors=128" /tmp/creek_palette.png
ffmpeg -y -hide_banner -loglevel error -i media/creek-water-godot-14s.mp4 -i /tmp/creek_palette.png \
  -lavfi "fps=10,scale=680:-1:flags=lanczos[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=3" \
  media/creek-water-godot-14s.gif
ls -lh media/creek-water-godot-14s.mp4 media/creek-water-godot-14s.gif
ffprobe -v error -show_entries format=duration,size -of default=nw=1 media/creek-water-godot-14s.mp4
ffprobe -v error -show_entries format=duration,size -of default=nw=1 media/creek-water-godot-14s.gif
echo "MEDIA_OK"
