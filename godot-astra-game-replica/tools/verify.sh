#!/usr/bin/env bash
# 《星火暖屿》一键验收：导入 → headless 600 帧 → smoke → 真实 GPU 启动 → perf → 截图矩阵 → 媒体自检。
# 用法：bash tools/verify.sh
# 产出：docs/verify_summary.txt；末行 ALL_PASS。
set -euo pipefail
cd "$(dirname "$0")/.."
SUMMARY="docs/verify_summary.txt"
: > "$SUMMARY"
log() { echo "$@" | tee -a "$SUMMARY"; }

log "== verify $(date '+%Y-%m-%d %H:%M:%S') =="
log "loadavg: $(sysctl -n vm.loadavg 2>/dev/null || echo n/a)"

log "== 1. import (headless --editor --quit) =="
godot --headless --path . --editor --quit > /tmp/astra_import.log 2>&1
if grep -nE "SCRIPT ERROR|Parse Error|SHADER ERROR|ERROR:" /tmp/astra_import.log >&2; then
  log "IMPORT_FAIL"; exit 1
fi
log "import clean"

log "== 2. headless 600 frames =="
godot --headless --path . --quit-after 600 > /tmp/astra_headless.log 2>&1
if grep -nE "SCRIPT ERROR|SHADER ERROR|ERROR:" /tmp/astra_headless.log >&2; then
  log "HEADLESS_FAIL"; exit 1
fi
log "headless 600 frames: 0 ERROR"

log "== 2b. shader compile (headless) =="
godot --headless --path . -s tools/compile_shaders.gd > /tmp/astra_shaders.log 2>&1 || true
tail -1 /tmp/astra_shaders.log | tee -a "$SUMMARY"
if grep -qE "SHADER ERROR|SCRIPT ERROR" /tmp/astra_shaders.log; then log "SHADER_FAIL"; exit 1; fi
grep -q "ASTRA_GAME_SHADERS_OK" /tmp/astra_shaders.log

log "== 3. smoke (pure GameSim) =="
godot --headless --path . -s tools/smoke_astra_game.gd > /tmp/astra_smoke.log 2>&1 || true
grep -E "checks=|SMOKE_" /tmp/astra_smoke.log | tail -2 | tee -a "$SUMMARY"
if grep -qE "SCRIPT ERROR|^ERROR:" /tmp/astra_smoke.log; then
  grep -nE "SCRIPT ERROR|^ERROR:" /tmp/astra_smoke.log >&2; log "SMOKE_FAIL"; exit 1
fi
grep -q "ASTRA_GAME_SMOKE_OK" /tmp/astra_smoke.log

log "== 4. real GPU boot (600 frames, no autoplay) =="
godot --path . --resolution 1280x720 --quit-after 600 > /tmp/astra_gpu_boot.log 2>&1 || true
if grep -nE "SCRIPT ERROR|SHADER ERROR|ERROR:" /tmp/astra_gpu_boot.log >&2; then
  log "GPU_BOOT_FAIL"; exit 1
fi
log "GPU: $(grep -m1 'OpenGL API' /tmp/astra_gpu_boot.log || true)"

log "== 5. real GPU perf probe =="
godot --path . --resolution 1280x720 -s tools/perf_astra_game.gd > /tmp/astra_perf.log 2>&1 || true
grep -E "^GPU=|^method=|fps=|PERF_" /tmp/astra_perf.log | tee -a "$SUMMARY"
grep -q "PERF_ASTRA_GAME_OK" /tmp/astra_perf.log

log "== 6. real GPU screenshots (12 x 1280x720) =="
godot --path . --resolution 1280x720 -s tools/screenshot_astra_game.gd > /tmp/astra_shots.log 2>&1 || true
tail -2 /tmp/astra_shots.log | tee -a "$SUMMARY"
grep -q "ASTRA_GAME_SHOTS_OK" /tmp/astra_shots.log
rm -f docs/shots/*.import

log "== 7. media self-check =="
test -f media/ember-isle-demo.mp4
test -f media/ember-isle-demo.gif
gif_bytes=$(stat -f%z media/ember-isle-demo.gif)
mp4_dur=$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 media/ember-isle-demo.mp4)
log "mp4: $(stat -f%z media/ember-isle-demo.mp4) bytes, ${mp4_dur}s; gif: ${gif_bytes} bytes"
test "$gif_bytes" -le 8388608

# README「效果展示」相对链接存在（2-3 图 + GIF）
for f in $(grep -oE '\]\((docs/shots/[^)]+|media/[^)]+)\)' README.md | sed -E 's/^\]\(//; s/\)$//'); do
  if [ ! -f "$f" ]; then log "README_LINK_MISSING $f"; exit 1; fi
done
log "README media links ok"

log "VERIFY_SUMMARY_OK"
log "ALL_PASS"
