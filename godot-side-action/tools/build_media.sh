#!/usr/bin/env bash
# 录制 14 s 自动演示（30 fps，420 帧）并编码 MP4 + GIF。
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p docs/video docs/media

echo "== record 14s movie =="
godot --path . --resolution 1280x720 \
  --write-movie docs/video/side_action.avi \
  --fixed-fps 30 --quit-after 440 scenes/demo.tscn 2>&1 | tee /tmp/side_action_movie.log | tail -5
if grep -Eq "SCRIPT ERROR" /tmp/side_action_movie.log; then
  grep -nE "SCRIPT ERROR" /tmp/side_action_movie.log >&2
  exit 1
fi
if grep -Eq "^ERROR:" /tmp/side_action_movie.log; then
  grep -nE "^ERROR:" /tmp/side_action_movie.log >&2
  exit 1
fi

echo "== encode MP4 =="
ffmpeg -y -hide_banner -loglevel error -i docs/video/side_action.avi -an \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart \
  docs/media/side_action.mp4

echo "== encode GIF =="
ffmpeg -y -hide_banner -loglevel error -i docs/media/side_action.mp4 \
  -vf "fps=12,scale=800:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=112:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=5" \
  -loop 0 docs/media/side_action.gif

echo "== media facts =="
ffprobe -v error -show_entries format=duration,size:stream=width,height,r_frame_rate \
  -of default=nw=1 docs/media/side_action.mp4
ls -lh docs/media/side_action.mp4 docs/media/side_action.gif
echo "SIDE_ACTION_MEDIA_OK"
