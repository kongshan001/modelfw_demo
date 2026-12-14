#!/usr/bin/env bash
# Record the 13 s showreel (17 effects x 23 frames @ 30 fps) and encode MP4 + GIF.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p docs/video

echo "== record 13s movie =="
godot --path . --resolution 1280x720 \
  --write-movie docs/video/astra_vfx_demo.avi \
  --fixed-fps 30 --quit-after 400 scenes/demo.tscn 2>&1 | tee /tmp/astra_movie.log | tail -4
if grep -Eq "SCRIPT ERROR|Shader compilation failed" /tmp/astra_movie.log; then
  grep -nE "SCRIPT ERROR|Shader compilation failed" /tmp/astra_movie.log >&2
  exit 1
fi

echo "== encode MP4 =="
ffmpeg -y -hide_banner -loglevel error -i docs/video/astra_vfx_demo.avi -an \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart \
  docs/astra_vfx_demo.mp4

echo "== encode GIF =="
ffmpeg -y -hide_banner -loglevel error -i docs/astra_vfx_demo.mp4 \
  -vf "fps=10,scale=800:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=112:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=5" \
  -loop 0 docs/astra_vfx_demo.gif

echo "== media facts =="
ffprobe -v error -show_entries format=duration,size:stream=width,height,r_frame_rate \
  -of default=nw=1 docs/astra_vfx_demo.mp4
ls -lh docs/astra_vfx_demo.mp4 docs/astra_vfx_demo.gif
echo "ASTRA_VFX_MEDIA_OK"
