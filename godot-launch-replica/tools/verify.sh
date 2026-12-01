#!/usr/bin/env bash
# 灯湾旅店验收：导入 / headless 启动 / smoke / 截图 / 性能。
set -euo pipefail
cd "$(dirname "$0")/.."

godot --headless --path . --editor --quit >/dev/null 2>&1
godot --headless --path . --quit-after 600 2>&1 | grep -E "SCRIPT ERROR|ERROR:" && { echo "STARTUP_ERROR"; exit 1; } || true
godot --headless --path . -s tools/smoke_launch.gd 2>&1 | tail -2
godot --path . --resolution 1280x720 -s tools/screenshot_launch.gd 2>&1 | tail -2
godot --path . --resolution 1280x720 -s tools/perf_launch.gd 2>&1 | grep LANTERN_BAY_PERF720
echo "LANTERN_BAY_VERIFY_DONE"
