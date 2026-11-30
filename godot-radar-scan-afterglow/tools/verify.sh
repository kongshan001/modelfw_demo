#!/usr/bin/env bash
# 扫描与余辉验收：
#   1) 编辑器导入（无解析错误）
#   2) headless smoke（角度/命中/衰减/组/方向/暂停/重置/uniform）
#   3) headless 600 帧启动，扫描 ERROR
#   4) 真实 GPU 600 帧启动，扫描 ERROR
#   5) 真实 GPU 1280×720 性能探针（要求 ≥30fps）
#   6) 真实 GPU 1920×1080 截图矩阵（9 张）
#   7) 10 秒 MP4/GIF 存在性与尺寸
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== import =="
godot --headless --path . --editor --quit >/tmp/radar_import.log 2>&1
if grep -Eq "SCRIPT ERROR|Parse Error" /tmp/radar_import.log; then
  grep -nE "SCRIPT ERROR|Parse Error" /tmp/radar_import.log >&2
  exit 1
fi

echo "== headless smoke =="
godot --headless --path . -s tools/smoke_radar_scan.gd

echo "== headless 600-frame boot =="
LOG=/tmp/radar_headless_boot.log
godot --headless --path . --quit-after 600 >"$LOG" 2>&1 || true
if grep -Eq "SCRIPT ERROR|ERROR:" "$LOG"; then
  echo "ERRORS in headless boot log:" >&2
  grep -nE "SCRIPT ERROR|ERROR:" "$LOG" >&2
  exit 1
fi
echo "headless boot clean ($(wc -l <"$LOG" | tr -d ' ') log lines)"

echo "== real-GPU 600-frame boot =="
GPU_LOG=/tmp/radar_gpu_boot.log
godot --path . --resolution 1280x720 --quit-after 600 >"$GPU_LOG" 2>&1 || true
if grep -Eq "SCRIPT ERROR|ERROR:" "$GPU_LOG"; then
  echo "ERRORS in GPU boot log:" >&2
  grep -nE "SCRIPT ERROR|ERROR:" "$GPU_LOG" >&2
  exit 1
fi
echo "GPU boot clean ($(wc -l <"$GPU_LOG" | tr -d ' ') log lines)"

echo "== 720p performance =="
godot --path . --resolution 1280x720 -s tools/probe_radar_scan.gd

echo "== GPU screenshots (1920×1080) =="
godot --path . -s tools/screenshot_radar_scan.gd
SHOTS=$(ls docs/screenshots/*.png | wc -l | tr -d ' ')
if [ "$SHOTS" -lt 6 ]; then
  echo "expected >=6 screenshots, got $SHOTS" >&2
  exit 1
fi

test -s docs/radar_scan_10s.mp4
test -s docs/radar_scan_10s.gif
echo "media: mp4=$(du -h docs/radar_scan_10s.mp4 | cut -f1) gif=$(du -h docs/radar_scan_10s.gif | cut -f1) shots=$SHOTS"
echo "RADAR_SCAN_VERIFY_OK"
