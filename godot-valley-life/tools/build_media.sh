#!/usr/bin/env bash
# AVI → MP4 + GIF（10 s，1280×720 MP4 / 800 px GIF）。ffmpeg 只用于编码，不是运行时依赖。
set -euo pipefail
SRC="${1:-/tmp/valley.avi}"
DIR="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$DIR/media"
ffmpeg -y -ss 0.4 -t 10 -i "$SRC" -c:v libx264 -pix_fmt yuv420p -crf 23 -preset medium -an "$DIR/media/valley-life-10s.mp4"
ffmpeg -y -ss 0.4 -t 10 -i "$SRC" -vf "fps=14,scale=800:-1:flags=lanczos,palettegen=max_colors=224:stats_mode=diff" /tmp/valley_palette.png
ffmpeg -y -ss 0.4 -t 10 -i "$SRC" -i /tmp/valley_palette.png -lavfi "fps=14,scale=800:-1:flags=lanczos[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=3" -loop 1 "$DIR/media/valley-life-10s.gif"
ls -lh "$DIR/media/valley-life-10s.mp4" "$DIR/media/valley-life-10s.gif"
