#!/usr/bin/env bash
# 一键验收：导入 → headless 600 → smoke → 真实 GPU 性能 → 截图。
# 用法：bash godot-mecha-infinite/tools/verify.sh
set -euo pipefail
cd "$(dirname "$0")/.."
export CC_LOADAVG="$(sysctl -n vm.loadavg 2>/dev/null | tr -d '{}' || echo n/a)"

echo "== import =="
godot --headless --path . --editor --quit >/tmp/mecha_import.log 2>&1

echo "== headless 600 =="
godot --headless --path . --quit-after 600 >/tmp/mecha_headless600.log 2>&1
if grep -qE "SCRIPT ERROR|SHADER ERROR|^ERROR:" /tmp/mecha_headless600.log; then
  echo "headless errors:"; grep -nE "SCRIPT ERROR|SHADER ERROR|^ERROR:" /tmp/mecha_headless600.log; exit 1
fi
echo "headless600: 0 ERROR"

echo "== smoke =="
godot --headless --path . -s tools/smoke_mecha_infinite.gd | tee /tmp/mecha_smoke.log | tail -2
grep -q "MECHA_INFINITE_SMOKE_OK" /tmp/mecha_smoke.log

echo "== perf (real GPU) =="
godot --path . --resolution 1280x720 -s tools/perf_mecha_infinite.gd | tee /tmp/mecha_perf.log | tail -4
grep -q "PERF_MECHA_INFINITE_OK" /tmp/mecha_perf.log

echo "== screenshots (real GPU) =="
godot --path . --resolution 1280x720 -s tools/screenshot_mecha_infinite.gd | tee /tmp/mecha_shots.log | tail -2
grep -q "MECHA_INFINITE_SHOTS_OK" /tmp/mecha_shots.log

echo "ALL_PASS"
