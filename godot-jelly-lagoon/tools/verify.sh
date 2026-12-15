#!/usr/bin/env bash
# 一键复现验收：editor 导入 / headless 600 帧 / smoke / perf / screenshots。
# 用法：bash tools/verify.sh
set -uo pipefail
cd "$(dirname "$0")/.."
PROJ="$PWD"
fail=0

echo "== 1/5 editor import =="
godot --headless --path "$PROJ" --editor --quit > /tmp/jl_import.log 2>&1 || fail=1
if grep -nE "SCRIPT ERROR|Parse Error|SHADER ERROR|^ERROR" /tmp/jl_import.log; then fail=1; fi

echo "== 2/5 headless 600 frames =="
godot --headless --path "$PROJ" --quit-after 600 > /tmp/jl_headless.log 2>&1 || fail=1
if grep -nE "ERROR" /tmp/jl_headless.log; then fail=1; fi
tail -1 /tmp/jl_headless.log

echo "== 3/5 smoke =="
godot --headless --path "$PROJ" -s tools/smoke_jelly_lagoon.gd > /tmp/jl_smoke.log 2>&1 || fail=1
tail -2 /tmp/jl_smoke.log
grep -q "JELLY_LAGOON_SMOKE_OK" /tmp/jl_smoke.log || fail=1

echo "== 4/5 perf (1280x720, real GPU) =="
godot --path "$PROJ" --resolution 1280x720 -s tools/perf_jelly_lagoon.gd > /tmp/jl_perf.log 2>&1 || fail=1
grep -E "fps=|PERF_" /tmp/jl_perf.log
grep -q "PERF_JELLY_LAGOON_OK" /tmp/jl_perf.log || fail=1

echo "== 5/5 screenshots (1280x720, real GPU) =="
godot --path "$PROJ" --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_jelly_lagoon.gd > /tmp/jl_shots.log 2>&1 || fail=1
tail -2 /tmp/jl_shots.log
grep -q "JELLY_LAGOON_SHOTS_OK" /tmp/jl_shots.log || fail=1

if [ $fail -eq 0 ]; then echo "VERIFY_OK"; else echo "VERIFY_FAIL"; fi
exit $fail
