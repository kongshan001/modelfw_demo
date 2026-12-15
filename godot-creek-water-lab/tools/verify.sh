#!/usr/bin/env bash
# 一键复现验收：editor 导入 / headless 600 帧 / smoke / perf / screenshots / 媒体存在性。
# 用法：bash tools/verify.sh
set -uo pipefail
cd "$(dirname "$0")/.."
PROJ="$PWD"
fail=0

echo "== 1/6 editor import =="
godot --headless --path "$PROJ" --editor --quit > /tmp/cw_import.log 2>&1 || fail=1
if grep -nE "SCRIPT ERROR|Parse Error|SHADER ERROR|^ERROR" /tmp/cw_import.log; then fail=1; fi

echo "== 2/6 headless 600 frames =="
godot --headless --path "$PROJ" --quit-after 600 > /tmp/cw_headless.log 2>&1 || fail=1
if grep -nE "ERROR" /tmp/cw_headless.log; then fail=1; fi
tail -1 /tmp/cw_headless.log

echo "== 3/6 smoke =="
godot --headless --path "$PROJ" -s tools/smoke_creek_water.gd > /tmp/cw_smoke.log 2>&1 || fail=1
tail -2 /tmp/cw_smoke.log
grep -q "CREEK_WATER_SMOKE_OK" /tmp/cw_smoke.log || fail=1

echo "== 4/6 perf (1280x720, real GPU) =="
godot --path "$PROJ" --resolution 1280x720 -s tools/perf_creek_water.gd > /tmp/cw_perf.log 2>&1 || fail=1
grep -E "fps=|PERF_" /tmp/cw_perf.log
grep -q "PERF_CREEK_WATER_OK" /tmp/cw_perf.log || fail=1

echo "== 5/6 screenshots (1280x720, real GPU) =="
godot --path "$PROJ" --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_creek_water.gd > /tmp/cw_shots.log 2>&1 || fail=1
tail -1 /tmp/cw_shots.log
grep -q "CREEK_WATER_SHOTS_OK" /tmp/cw_shots.log || fail=1

echo "== 6/6 media presence =="
for f in media/creek-water-godot-14s.mp4 media/creek-water-godot-14s.gif; do
  if [[ -f "$f" ]]; then echo "OK $f $(wc -c < "$f") bytes"; else echo "MISSING $f"; fail=1; fi
done

if [ $fail -eq 0 ]; then echo "VERIFY_OK"; else echo "VERIFY_FAIL"; fi
exit $fail
