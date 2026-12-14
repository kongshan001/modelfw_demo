#!/usr/bin/env bash
# Full acceptance: import -> shader compile -> smoke -> headless boot ->
# GPU boot (auto-play) -> perf probe.
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== import =="
godot --headless --path . --editor --quit >/tmp/astra_import.log 2>&1
if grep -Eq "SCRIPT ERROR|Parse Error|SHADER ERROR" /tmp/astra_import.log; then
  grep -nE "SCRIPT ERROR|Parse Error|SHADER ERROR" /tmp/astra_import.log >&2
  exit 1
fi

echo "== shader compile check =="
godot --headless --path . -s tools/compile_shaders.gd 2>&1 | tee /tmp/astra_shaders.log | tail -1
grep -q "ASTRA_VFX_SHADERS_OK" /tmp/astra_shaders.log
if grep -q "SHADER ERROR" /tmp/astra_shaders.log; then
  grep -n "SHADER ERROR" /tmp/astra_shaders.log >&2
  exit 1
fi

echo "== smoke =="
godot --headless --path . -s tools/smoke_astra_vfx.gd 2>&1 | tee /tmp/astra_smoke.log | tail -1
grep -q "ASTRA_VFX_SMOKE_OK" /tmp/astra_smoke.log
grep -q "failures=0" /tmp/astra_smoke.log

echo "== headless 600-frame boot =="
godot --headless --path . --quit-after 600 >/tmp/astra_headless_boot.log 2>&1
if grep -Eq "SCRIPT ERROR|ERROR:" /tmp/astra_headless_boot.log; then
  grep -nE "SCRIPT ERROR|ERROR:" /tmp/astra_headless_boot.log >&2
  exit 1
fi
echo "headless boot clean"

echo "== real-GPU 600-frame autoplay boot =="
godot --path . --resolution 1280x720 --quit-after 600 >/tmp/astra_gpu_boot.log 2>&1
if grep -Eq "SCRIPT ERROR|ERROR:" /tmp/astra_gpu_boot.log; then
  grep -nE "SCRIPT ERROR|ERROR:" /tmp/astra_gpu_boot.log >&2
  exit 1
fi
echo "GPU boot clean"

echo "== perf probe =="
godot --path . --resolution 1280x720 -s tools/probe_astra_vfx.gd 2>&1 | tee /tmp/astra_probe.log | tail -2
grep -q "ASTRA_VFX_PROBE_OK" /tmp/astra_probe.log
echo "ASTRA_VFX_VERIFY_OK"
