#!/usr/bin/env bash
# Record the 10 s showreel, encode MP4/GIF and build labeled A/B sheets.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p docs/video docs/shots

echo "== record 10s movie =="
godot --path . --resolution 1280x720 \
  --write-movie docs/video/fx_lab.avi \
  --fixed-fps 30 --quit-after 300 scenes/demo.tscn 2>&1 | tee /tmp/fx_movie.log | tail -4
if grep -Eq "SCRIPT ERROR|Shader compilation failed" /tmp/fx_movie.log; then
  grep -nE "SCRIPT ERROR|Shader compilation failed" /tmp/fx_movie.log >&2
  exit 1
fi

echo "== encode MP4 =="
ffmpeg -y -hide_banner -loglevel error -i docs/video/fx_lab.avi -an \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart \
  docs/fx_lab_10s.mp4

echo "== encode GIF (<= 8 MiB) =="
ffmpeg -y -hide_banner -loglevel error -i docs/fx_lab_10s.mp4 \
  -vf "fps=10,scale=800:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=5" \
  -loop 0 docs/fx_lab_10s.gif
SIZE=$(wc -c < docs/fx_lab_10s.gif | tr -d ' ')
if [ "$SIZE" -gt 8388608 ]; then
  echo "GIF too large ($SIZE), retrying at 720px / 96 colors" >&2
  ffmpeg -y -hide_banner -loglevel error -i docs/fx_lab_10s.mp4 \
    -vf "fps=10,scale=720:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=96:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=5" \
    -loop 0 docs/fx_lab_10s.gif
  SIZE=$(wc -c < docs/fx_lab_10s.gif | tr -d ' ')
fi
if [ "$SIZE" -gt 8388608 ]; then
  echo "GIF still > 8 MiB: $SIZE" >&2
  exit 1
fi

echo "== labeled A/B sheets =="
python3 tools/make_comparison.py

echo "== media facts =="
ffprobe -v error -show_entries format=duration,size:stream=width,height,r_frame_rate \
  -of default=nw=1 docs/fx_lab_10s.mp4
ls -lh docs/fx_lab_10s.mp4 docs/fx_lab_10s.gif docs/shots/13_fish_comparison.png docs/shots/14_slash_comparison.png
echo "FX_LAB_MEDIA_OK"
