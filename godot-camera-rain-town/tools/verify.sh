#!/usr/bin/env bash
# Camera Rain Town 验收：
#   导入 / headless smoke / headless 600 帧 / 真实 GPU 600 帧 /
#   1920×1080 截图矩阵 / 720p 与 1080p 性能探针。
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== import =="
godot --headless --path . --editor --quit >/tmp/crt_import.log 2>&1
if grep -Eq "SCRIPT ERROR|Parse Error" /tmp/crt_import.log; then
  grep -nE "SCRIPT ERROR|Parse Error" /tmp/crt_import.log >&2
  exit 1
fi

echo "== headless smoke =="
godot --headless --path . -s tools/smoke_camera_rain.gd | tee /tmp/crt_smoke.log

echo "== headless 600-frame boot =="
godot --headless --path . --quit-after 600 >/tmp/crt_headless600.log 2>&1 || true
if grep -Eq "SCRIPT ERROR|ERROR:" /tmp/crt_headless600.log; then
  echo "ERRORS in headless boot:" >&2
  grep -nE "SCRIPT ERROR|ERROR:" /tmp/crt_headless600.log >&2
  exit 1
fi
echo "headless boot clean"

echo "== real-GPU 600-frame boot =="
godot --path . --resolution 1280x720 --quit-after 600 >/tmp/crt_gpu600.log 2>&1 || true
if grep -Eq "SCRIPT ERROR|ERROR:" /tmp/crt_gpu600.log; then
  echo "ERRORS in GPU boot:" >&2
  grep -nE "SCRIPT ERROR|ERROR:" /tmp/crt_gpu600.log >&2
  exit 1
fi
echo "GPU boot clean"

echo "== 1920x1080 screenshots =="
godot --path . -s tools/screenshot_camera_rain.gd | tee /tmp/crt_shots.log

echo "== 1280x720 probe =="
godot --path . --resolution 1280x720 -s tools/probe_camera_rain.gd | tee /tmp/crt_probe720.log

echo "== 1920x1080 probe =="
godot --path . -s tools/probe_camera_rain_1080.gd | tee /tmp/crt_probe1080.log

echo "CAMERA_RAIN_VERIFY_OK"
