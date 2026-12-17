#!/usr/bin/env bash
# 录制 12–15s 实机 autoplay 演示（Godot Movie Maker 30fps，1280x720）→ MP4 + GIF。
# 用法：bash tools/build_media.sh
set -euo pipefail
cd "$(dirname "$0")/.."
RAW="/tmp/astra_game_demo.avi"
TMP_WAR=""

free_mb=$(df -m /tmp | awk 'NR==2 {print $4}')
if [ "$free_mb" -lt 120 ] && [ -f /tmp/astra_game_ref/ref.mp4 ]; then
  # 磁盘紧张时，用本地参考视频腾一点临时空间（参考帧本来就不入库）
  rm -f /tmp/astra_game_ref/sheet_*.jpg /tmp/astra_game_ref/big_*.jpg /tmp/astra_game_ref/f2/*.jpg 2>/dev/null || true
fi

echo "== record autoplay movie (30 fps, ~14.7 s) =="
rm -f "$RAW"
godot --path . --resolution 1280x720 \
  --write-movie "$RAW" --fixed-fps 30 --quit-after 600 -- --autoplay \
  > /tmp/astra_movie.log 2>&1
grep -E "^\[auto\]" /tmp/astra_movie.log | tail -8
if grep -Eq "SCRIPT ERROR|Shader compilation failed" /tmp/astra_movie.log; then
  grep -nE "SCRIPT ERROR|Shader compilation failed" /tmp/astra_movie.log >&2
  exit 1
fi

echo "== encode MP4 =="
ffmpeg -y -hide_banner -loglevel error -i "$RAW" -an \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart \
  media/ember-isle-demo.mp4

echo "== encode GIF =="
ffmpeg -y -hide_banner -loglevel error -i media/ember-isle-demo.mp4 \
  -vf "fps=10,scale=800:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=112:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=5" \
  -loop 0 media/ember-isle-demo.gif

rm -f "$RAW"
echo "== media facts =="
ffprobe -v error -show_entries format=duration,size:stream=width,height,r_frame_rate \
  -of default=nw=1 media/ember-isle-demo.mp4
ls -lh media/ember-isle-demo.mp4 media/ember-isle-demo.gif
echo "ASTRA_GAME_MEDIA_OK"
