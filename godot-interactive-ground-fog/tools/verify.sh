#!/usr/bin/env bash
# 全量验收：导入 / headless smoke / headless 600 / 真实 GPU 600 / 交互读回 /
# 物理探针（3 档速度）/ 分层探针 / 随机扰动探针 / 性能 / 截图矩阵 /
# 物理/分层/扰动 before-after / 媒体存在性。
# 性能硬门禁为默认中档 ≥30 FPS 且 P95 ≤33.3ms。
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

echo "== GPU physics probe (wake / vortices / recovery, 2/5/8 m/s) =="
godot --path . --resolution 1280x720 -s tools/probe_physics.gd

echo "== GPU layer probe (retention / 3 layers / 4 zones) =="
godot --path . --resolution 1280x720 -s tools/probe_layers.gd

echo "== GPU perturb probe (10s activity / no cycle / wake turbulence) =="
godot --path . --resolution 1280x720 -s tools/probe_perturb.gd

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

echo "== physics before/after screenshots (same camera poses) =="
FOG_SHOT_DIR=res://docs/screenshots_physics_after \
  godot --path . --resolution 1280x720 -s tools/screenshot_physics.gd
PSHOTS=$(find docs/screenshots_physics_after -name '*.png' | wc -l | tr -d ' ')
if [ "$PSHOTS" -lt 8 ]; then
  echo "expected >=8 physics screenshots, got $PSHOTS" >&2
  exit 1
fi
echo "physics screenshots: $PSHOTS (before: $(find docs/screenshots_physics_before -name '*.png' | wc -l | tr -d ' '))"

echo "== layer before/after screenshots (same camera poses) =="
FOG_SHOT_DIR=res://docs/screenshots_layers_after \
  godot --path . --resolution 1280x720 -s tools/screenshot_layers.gd
LSHOTS=$(find docs/screenshots_layers_after -name '*.png' | wc -l | tr -d ' ')
if [ "$LSHOTS" -lt 10 ]; then
  echo "expected >=10 layer screenshots, got $LSHOTS" >&2
  exit 1
fi
echo "layer screenshots: $LSHOTS (before: $(find docs/screenshots_layers_before -name '*.png' | wc -l | tr -d ' '))"

echo "== perturb before/after screenshots (same camera poses) =="
FOG_SHOT_DIR=res://docs/screenshots_perturb_after \
  godot --path . --resolution 1280x720 -s tools/screenshot_perturb.gd
QSHOTS=$(find docs/screenshots_perturb_after -name '*.png' | wc -l | tr -d ' ')
if [ "$QSHOTS" -lt 12 ]; then
  echo "expected >=12 perturb screenshots, got $QSHOTS" >&2
  exit 1
fi
echo "perturb screenshots: $QSHOTS (before: $(find docs/screenshots_perturb_before -name '*.png' | wc -l | tr -d ' '))"

echo "== media =="
test -s docs/ground_fog_10s.mp4
test -s docs/ground_fog_10s.gif
test -s docs/ground_fog_physics_10s.mp4
test -s docs/ground_fog_physics_10s.gif
test -s docs/ground_fog_layers_10s.mp4
test -s docs/ground_fog_layers_10s.gif
test -s docs/ground_fog_perturb_10s.mp4
test -s docs/ground_fog_perturb_10s.gif
MP4_DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 docs/ground_fog_10s.mp4)
GIF_DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 docs/ground_fog_10s.gif)
PMP4_DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 docs/ground_fog_physics_10s.mp4)
PGIF_DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 docs/ground_fog_physics_10s.gif)
LMP4_DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 docs/ground_fog_layers_10s.mp4)
LGIF_DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 docs/ground_fog_layers_10s.gif)
QMP4_DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 docs/ground_fog_perturb_10s.mp4)
QGIF_DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 docs/ground_fog_perturb_10s.gif)
echo "media: mp4=${MP4_DUR}s gif=${GIF_DUR}s physics_mp4=${PMP4_DUR}s physics_gif=${PGIF_DUR}s layers_mp4=${LMP4_DUR}s layers_gif=${LGIF_DUR}s perturb_mp4=${QMP4_DUR}s perturb_gif=${QGIF_DUR}s shots=$SHOTS"

echo "== rework-S evidence =="
test -s docs/rework-S/ground_fog_reworkS_5s.mp4
test -s docs/rework-S/ground_fog_reworkS_5s.gif
test -s docs/rework-S/engineer/measurements.json
test -s docs/rework-S/engineer/01_topdown_still.png
test -s docs/rework-S/engineer/02_topdown_wake.png
echo "rework-S media + measurements present"

echo "GROUND_FOG_VERIFY_OK"
