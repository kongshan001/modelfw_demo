#!/usr/bin/env bash
# 一键验收：headless 导入 → 600 帧 0 ERROR → smoke → 真实 GPU 性能 → 截图 → 媒体文件自检。
# 用法：bash tools/verify.sh
set -euo pipefail
cd "$(dirname "$0")/.."
export CC_LOADAVG="$(sysctl -n vm.loadavg 2>/dev/null | tr -d '{}' || echo n/a)"

echo "== import =="
godot --headless --path . --editor --quit >/tmp/gb_import.log 2>&1

echo "== headless 600 =="
godot --headless --path . --quit-after 600 >/tmp/gb_headless600.log 2>&1
if grep -qE "SCRIPT ERROR|SHADER ERROR|^ERROR:" /tmp/gb_headless600.log; then
  echo "headless errors:"; grep -nE "SCRIPT ERROR|SHADER ERROR|^ERROR:" /tmp/gb_headless600.log; exit 1
fi

echo "== smoke =="
godot --headless --path . -s tools/smoke_giant_back.gd > /tmp/gb_smoke.log 2>&1 || true
tail -2 /tmp/gb_smoke.log
if grep -qE "SCRIPT ERROR|SHADER ERROR|^ERROR:" /tmp/gb_smoke.log; then
  echo "smoke errors:"; grep -nE "SCRIPT ERROR|SHADER ERROR|^ERROR:" /tmp/gb_smoke.log; exit 1
fi
grep -q "GIANT_BACK_SMOKE_OK" /tmp/gb_smoke.log

echo "== perf (real GPU) =="
godot --path . --resolution 1280x720 -s tools/perf_giant_back.gd > /tmp/gb_perf.log 2>&1 || true
grep -E "^r0|PERF_GIANT_BACK" /tmp/gb_perf.log
grep -q "PERF_GIANT_BACK_OK" /tmp/gb_perf.log

echo "== screenshots (real GPU) =="
godot --path . --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_giant_back.gd > /tmp/gb_shots.log 2>&1 || true
tail -1 /tmp/gb_shots.log
grep -q "GIANT_BACK_SHOTS_OK" /tmp/gb_shots.log

echo "== media files =="
for f in media/giant-back-trial-12s.mp4 media/giant-back-trial-12s.gif; do
  test -f "$f" || { echo "missing $f"; exit 1; }
done
test $(stat -f%z media/giant-back-trial-12s.gif) -le 8388608

echo "ALL_PASS"
