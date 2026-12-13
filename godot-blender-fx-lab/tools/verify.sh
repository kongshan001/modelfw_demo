#!/usr/bin/env bash
# Full FX lab acceptance:
#   import -> GLB assertions -> smoke -> headless boot -> GPU boot -> probe
#   -> 12 screenshots -> 10 s MP4/GIF + A/B sheets.
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== import =="
godot --headless --path . --editor --quit >/tmp/fx_import_verify.log 2>&1
if grep -Eq "SCRIPT ERROR|Parse Error" /tmp/fx_import_verify.log; then
  grep -nE "SCRIPT ERROR|Parse Error" /tmp/fx_import_verify.log >&2
  exit 1
fi

echo "== GLB verify =="
godot --headless --path . -s tools/verify_import.gd | tee /tmp/fx_verify.log | tail -2
grep -q "FX_LAB_VERIFY_OK" /tmp/fx_verify.log

echo "== smoke =="
godot --headless --path . -s tools/smoke_fx_lab.gd | tee /tmp/fx_smoke_verify.log | tail -2
grep -q "FX_LAB_SMOKE_OK" /tmp/fx_smoke_verify.log
grep -q "failures=0" /tmp/fx_smoke_verify.log

echo "== headless 600-frame boot =="
godot --headless --path . --quit-after 600 >/tmp/fx_headless_boot.log 2>&1 || true
if grep -Eq "SCRIPT ERROR|ERROR:" /tmp/fx_headless_boot.log; then
  grep -nE "SCRIPT ERROR|ERROR:" /tmp/fx_headless_boot.log >&2
  exit 1
fi
echo "headless boot clean"

echo "== real-GPU 600-frame boot =="
godot --path . --resolution 1280x720 --quit-after 600 >/tmp/fx_gpu_boot_verify.log 2>&1 || true
if grep -Eq "SCRIPT ERROR|ERROR:" /tmp/fx_gpu_boot_verify.log; then
  grep -nE "SCRIPT ERROR|ERROR:" /tmp/fx_gpu_boot_verify.log >&2
  exit 1
fi
echo "GPU boot clean"

echo "== 1280x720 probe =="
godot --path . --resolution 1280x720 -s tools/probe_fx_lab.gd | tee /tmp/fx_probe_verify.log | tail -2
grep -q "FX_LAB_PROBE_OK" /tmp/fx_probe_verify.log

echo "== screenshots =="
godot --path . --resolution 1280x720 -s tools/capture_shots.gd | tee /tmp/fx_shots_verify.log | tail -2
SHOTS=$(ls docs/shots/*.png | wc -l | tr -d ' ')
if [ "$SHOTS" -lt 12 ]; then
  echo "expected >=12 screenshots, got $SHOTS" >&2
  exit 1
fi

echo "== media =="
bash tools/build_media.sh
test -s docs/fx_lab_10s.mp4
test -s docs/fx_lab_10s.gif
test -s docs/shots/13_fish_comparison.png

echo "FX_LAB_VERIFY_OK shots=$SHOTS"
