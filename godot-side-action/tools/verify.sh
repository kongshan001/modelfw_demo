#!/usr/bin/env bash
# 一键验收：导入 → headless 600 帧 → smoke → 截图 → 媒体 → 性能。
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== import =="
godot --headless --path . --editor --quit > /tmp/side_action_import.log 2>&1
if grep -Eq "SCRIPT ERROR|^ERROR:" /tmp/side_action_import.log; then grep -nE "SCRIPT ERROR|^ERROR:" /tmp/side_action_import.log >&2; exit 1; fi

echo "== headless 600 frames =="
godot --headless --path . --quit-after 600 > /tmp/side_action_headless.log 2>&1
if grep -Eq "SCRIPT ERROR|^ERROR:" /tmp/side_action_headless.log; then grep -nE "SCRIPT ERROR|^ERROR:" /tmp/side_action_headless.log >&2; exit 1; fi

echo "== smoke =="
godot --headless --path . -s tools/smoke_side_action.gd 2>&1 | tail -1

echo "== screenshots (real GPU) =="
godot --path . --resolution 1280x720 -s tools/screenshot_side_action.gd 2>&1 | tail -1

echo "== media (Movie Maker + ffmpeg) =="
bash tools/build_media.sh 2>&1 | tail -1

echo "== perf (real GPU) =="
godot --path . --resolution 1280x720 -s tools/perf_side_action.gd 2>&1 | tail -1

echo "SIDE_ACTION_VERIFY_OK"
