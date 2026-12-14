#!/usr/bin/env bash
# AVI → MP4 + GIF（13.5 s 1280×720 MP4 / 6.4 s 640px GIF ≤8MB）。ffmpeg 只用于编码，不是运行时依赖。
set -euo pipefail
SRC="${1:-/tmp/fs_tour.avi}"
DIR="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$DIR/media"
ffmpeg -y -loglevel error -ss 0.3 -t 13.5 -i "$SRC" -c:v libx264 -pix_fmt yuv420p -crf 23 -preset medium -an "$DIR/media/four-seasons-tour-13s.mp4"
ffmpeg -y -loglevel error -ss 0.6 -t 6.4 -i "$SRC" -vf "fps=11,scale=640:-1:flags=lanczos,palettegen=max_colors=160:stats_mode=diff" /tmp/fs_palette.png
ffmpeg -y -loglevel error -ss 0.6 -t 6.4 -i "$SRC" -i /tmp/fs_palette.png -lavfi "fps=11,scale=640:-1:flags=lanczos[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=3" -loop 1 "$DIR/media/four-seasons-tour.gif"
ls -lh "$DIR/media/four-seasons-tour-13s.mp4" "$DIR/media/four-seasons-tour.gif"
