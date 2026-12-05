#!/usr/bin/env bash
# 一键验收：导入 → headless 600 → smoke → 真实 GPU 性能 → 截图 → 差异。
# 用法：bash tools/verify.sh
set -euo pipefail
cd "$(dirname "$0")/.."
export CC_LOADAVG="$(sysctl -n vm.loadavg 2>/dev/null | tr -d '{}' || echo n/a)"

echo "== import =="
godot --headless --path . --editor --quit >/tmp/ll_import.log 2>&1

echo "== headless 600 =="
godot --headless --path . --quit-after 600 >/tmp/ll_headless600.log 2>&1
if grep -qE "SCRIPT ERROR|SHADER ERROR|^ERROR:" /tmp/ll_headless600.log; then
  echo "headless errors:"; grep -nE "SCRIPT ERROR|SHADER ERROR|^ERROR:" /tmp/ll_headless600.log; exit 1
fi

echo "== smoke =="
godot --headless --path . -s tools/smoke_lighting_layers.gd | tee /tmp/ll_smoke.log | tail -4
grep -q "LIGHTING_LAYERS_SMOKE_OK" /tmp/ll_smoke.log

echo "== perf (real GPU) =="
godot --path . --resolution 1280x720 -s tools/perf_lighting_layers.gd | tee /tmp/ll_perf.log | tail -6
grep -q "PERF_LIGHTING_LAYERS_OK" /tmp/ll_perf.log

echo "== screenshots (real GPU) =="
godot --path . --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_lighting_layers.gd | tee /tmp/ll_shots.log | tail -3
grep -q "LIGHTING_LAYERS_SHOTS_OK" /tmp/ll_shots.log

echo "== image diff =="
python3 tools/image_diff.py | tee /tmp/ll_diff.log
grep -q "DIFF_REPORT_OK" /tmp/ll_diff.log

echo "ALL_PASS"
