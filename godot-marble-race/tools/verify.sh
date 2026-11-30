#!/usr/bin/env bash
# 滚珠冲刺验收：
#   1) 导入；2) smoke 68 项；3) headless 600 帧；4) 真实 GPU 900 帧 autoplay；
#   5) 720p/1080p 性能探针；6) 截图与视频存在性/元数据。
# FULL=1 会重新生成 10 张截图和 10s MP4/GIF。
set -euo pipefail
cd "$(dirname "$0")/.."

if [ "${FULL:-0}" = "1" ]; then
  echo "== regenerate screenshots =="
  godot --path . --fixed-fps 60 -s tools/screenshot_marble_race.gd | tail -12
  echo "== regenerate media =="
  bash tools/build_media.sh
fi

echo "== import =="
godot --headless --path . --editor --quit >/tmp/marble_import.log 2>&1
if grep -Eq "SCRIPT ERROR|Parse Error" /tmp/marble_import.log; then
  grep -nE "SCRIPT ERROR|Parse Error" /tmp/marble_import.log >&2
  exit 1
fi

echo "== smoke =="
godot --headless --path . -s tools/smoke_marble_race.gd | tee /tmp/marble_smoke.log | tail -4
grep -q "MARBLE_RACE_SMOKE_OK" /tmp/marble_smoke.log

echo "== headless 600-frame boot =="
godot --headless --path . --quit-after 600 >/tmp/marble_headless_boot.log 2>&1 || true
if grep -Eq "SCRIPT ERROR|ERROR:" /tmp/marble_headless_boot.log; then
  echo "ERRORS in headless boot:" >&2
  grep -nE "SCRIPT ERROR|ERROR:" /tmp/marble_headless_boot.log >&2
  exit 1
fi
echo "headless boot clean ($(wc -l < /tmp/marble_headless_boot.log | tr -d ' ') lines)"

echo "== real-GPU 900-frame autoplay boot =="
godot --path . --resolution 1280x720 --quit-after 900 -- --autoplay >/tmp/marble_gpu_boot.log 2>&1 || true
if grep -Eq "SCRIPT ERROR|ERROR:" /tmp/marble_gpu_boot.log; then
  echo "ERRORS in GPU boot:" >&2
  grep -nE "SCRIPT ERROR|ERROR:" /tmp/marble_gpu_boot.log >&2
  exit 1
fi
echo "GPU boot clean ($(wc -l < /tmp/marble_gpu_boot.log | tr -d ' ') lines)"

echo "== 720p perf =="
godot --path . --resolution 1280x720 -s tools/perf_marble_race.gd | tee /tmp/marble_perf720.log | tail -2
grep -q "MARBLE_RACE_PERF720_OK" /tmp/marble_perf720.log

echo "== 1080p perf =="
godot --path . -s tools/perf_marble_race_1080.gd | tee /tmp/marble_perf1080.log | tail -2
grep -q "MARBLE_RACE_PERF1080_OK" /tmp/marble_perf1080.log

echo "== screenshots =="
COUNT=$(find docs/shots -maxdepth 1 -name '*.png' | wc -l | tr -d ' ')
if [ "$COUNT" -lt 6 ]; then
  echo "expected >=6 screenshots, got $COUNT" >&2
  exit 1
fi
echo "screenshots=$COUNT"

echo "== media =="
test -s docs/shots/marble_race_10s.mp4
test -s docs/shots/marble_race_10s.gif
if command -v ffprobe >/dev/null 2>&1; then
  MP4_META=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -show_entries format=duration -of csv=p=0 docs/shots/marble_race_10s.mp4 | tr '\n' ' ')
  GIF_META=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -show_entries format=duration -of csv=p=0 docs/shots/marble_race_10s.gif | tr '\n' ' ')
  echo "mp4=$MP4_META gif=$GIF_META"
fi
echo "media: mp4=$(du -h docs/shots/marble_race_10s.mp4 | cut -f1) gif=$(du -h docs/shots/marble_race_10s.gif | cut -f1)"
echo "MARBLE_RACE_VERIFY_OK"
