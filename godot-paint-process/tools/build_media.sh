#!/usr/bin/env bash
# Record the 13.6 s showreel (52 s painting at 4x + final hold, real UI) and encode MP4 + GIF.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p docs
AVI=/tmp/paint_process_demo.avi
rm -f "$AVI" docs/paint_process_demo.mp4 docs/paint_process_demo.gif

echo "== record 13.6 s movie (--speed=4, fixed 30 fps) =="
godot --path . --resolution 1280x720 \
  --write-movie "$AVI" --fixed-fps 30 --quit-after 408 -- --speed=4 \
  2>&1 | tee /tmp/paint_process_movie.log | tail -4
if grep -Eq "SCRIPT ERROR" /tmp/paint_process_movie.log; then
  grep -nE "SCRIPT ERROR" /tmp/paint_process_movie.log >&2
  exit 1
fi

echo "== encode MP4 =="
ffmpeg -y -hide_banner -loglevel error -i "$AVI" -an \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart \
  docs/paint_process_demo.mp4

echo "== encode GIF =="
ffmpeg -y -hide_banner -loglevel error -i docs/paint_process_demo.mp4 \
  -vf "fps=10,scale=800:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=5" \
  -loop 0 docs/paint_process_demo.gif

echo "== media facts =="
ffprobe -v error -show_entries format=duration,size:stream=width,height,r_frame_rate \
  -of default=nw=1 docs/paint_process_demo.mp4
ls -lh docs/paint_process_demo.mp4 docs/paint_process_demo.gif
rm -f "$AVI"
echo "PAINT_PROCESS_MEDIA_OK"
