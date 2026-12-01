#!/usr/bin/env bash
# 全量验收：导入 / headless smoke / headless 600 / 真实 GPU 600 / 交互读回 /
# 性能 / 截图矩阵 / 媒体存在性。性能硬门禁为默认中档 ≥30 FPS。
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== import =="
godot --headless --path . --editor --quit >/tmp/ground_fog_import.log 2>&1
if grep -Eq "SCRIPT ERROR|Parse Error|SHADER ERROR" /tmp/ground_fog_import.log; then
  grep -nE "SCRIPT ERROR|Parse Error|SHADER ERROR" /tmp/ground_fog_import.log >&2
  exit 1
fi

echo "== headless smoke =="
godot --headless --path . -s tools/smoke_ground_fog.gd

echo "== headless 600-frame boot =="
LOG=/tmp/ground_fog_headless600.log
godot --headless --path . --quit-after 600 >"$LOG" 2>&1 || true
if grep -Eq "SCRIPT ERROR|ERROR:|SHADER ERROR" "$LOG"; then
  grep -nE "SCRIPT ERROR|ERROR:|SHADER ERROR" "$LOG" >&2
  exit 1
fi
echo "headless clean ($(wc -l <"$LOG" | tr -d ' ') log lines)"

echo "== real-GPU 600-frame boot =="
GPU_LOG=/tmp/ground_fog_gpu600.log
godot --path . --resolution 1280x720 --quit-after 600 >"$GPU_LOG" 2>&1 || true
if grep -Eq "SCRIPT ERROR|ERROR:|SHADER ERROR" "$GPU_LOG"; then
  grep -nE "SCRIPT ERROR|ERROR:|SHADER ERROR" "$GPU_LOG" >&2
  exit 1
fi
echo "GPU clean ($(wc -l <"$GPU_LOG" | tr -d ' ') log lines)"

echo "== GPU interaction probe =="
godot --path . --resolution 1280x720 -s tools/probe_interaction.gd

echo "== performance probe =="
godot --path . --resolution 1280x720 -s tools/probe_ground_fog.gd

echo "== screenshots =="
godot --path . --resolution 1280x720 -s tools/screenshot_ground_fog.gd
SHOTS=$(find docs/screenshots -name '*.png' | wc -l | tr -d ' ')
if [ "$SHOTS" -lt 6 ]; then
  echo "expected >=6 screenshots, got $SHOTS" >&2
  exit 1
fi
echo "screenshots: $SHOTS"

echo "== media =="
test -s docs/ground_fog_10s.mp4
test -s docs/ground_fog_10s.gif
MP4_DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 docs/ground_fog_10s.mp4)
GIF_DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 docs/ground_fog_10s.gif)
echo "media: mp4=${MP4_DUR}s gif=${GIF_DUR}s shots=$SHOTS"
echo "GROUND_FOG_VERIFY_OK"
