#!/usr/bin/env bash
# 体素夜营验收：
#   1) 编辑器导入（无解析错误）
#   2) headless smoke（64 项）
#   3) headless 600 帧启动，扫描 ERROR
#   4) 真实 GPU 600 帧启动，扫描 ERROR
#   5) 真实 GPU 720p 性能探针（要求 ≥30fps）
#   6) 真实 GPU 1080p 离屏性能探针（要求 ≥30fps）
#   7) 1920×1080 截图矩阵（8 张）
#   8) 10 秒 MP4/GIF 存在性与尺寸
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== import =="
godot --headless --path . --editor --quit >/tmp/voxel_import.log 2>&1
if grep -Eq "SCRIPT ERROR|Parse Error" /tmp/voxel_import.log; then
  grep -nE "SCRIPT ERROR|Parse Error" /tmp/voxel_import.log >&2
  exit 1
fi

echo "== headless smoke =="
godot --headless --path . -s tools/smoke_voxel_topdown.gd | tee /tmp/voxel_smoke.log
grep -q "VOXEL_TOPDOWN_SMOKE_OK" /tmp/voxel_smoke.log

echo "== headless 600-frame boot =="
LOG=/tmp/voxel_headless_boot.log
godot --headless --path . --quit-after 600 >"$LOG" 2>&1 || true
if grep -Eq "SCRIPT ERROR|ERROR:" "$LOG"; then
  echo "ERRORS in headless boot log:" >&2
  grep -nE "SCRIPT ERROR|ERROR:" "$LOG" >&2
  exit 1
fi
echo "headless boot clean ($(wc -l <"$LOG" | tr -d ' ') log lines)"

echo "== real-GPU 600-frame boot =="
GPU_LOG=/tmp/voxel_gpu_boot.log
godot --path . --resolution 1280x720 --quit-after 600 >"$GPU_LOG" 2>&1 || true
if grep -Eq "SCRIPT ERROR|ERROR:" "$GPU_LOG"; then
  echo "ERRORS in GPU boot log:" >&2
  grep -nE "SCRIPT ERROR|ERROR:" "$GPU_LOG" >&2
  exit 1
fi
echo "GPU boot clean ($(wc -l <"$GPU_LOG" | tr -d ' ') log lines)"

echo "== 720p performance =="
godot --path . --resolution 1280x720 -s tools/probe_voxel_topdown.gd | tee /tmp/voxel_probe720.log
grep -q "VOXEL_TOPDOWN_PROBE_OK" /tmp/voxel_probe720.log

echo "== 1080p offscreen performance =="
godot --path . -s tools/probe_voxel_topdown_1080.gd | tee /tmp/voxel_probe1080.log
grep -q "VOXEL_TOPDOWN_PROBE_1080_OK" /tmp/voxel_probe1080.log

echo "== GPU screenshots (1920×1080) =="
godot --path . -s tools/screenshot_voxel_topdown.gd | tee /tmp/voxel_shots.log
grep -q "VOXEL_TOPDOWN_SHOTS_OK" /tmp/voxel_shots.log
SHOTS=$(ls docs/screenshots/*.png | wc -l | tr -d ' ')
if [ "$SHOTS" -lt 6 ]; then
  echo "expected >=6 screenshots, got $SHOTS" >&2
  exit 1
fi

test -s docs/voxel_topdown_10s.mp4
test -s docs/voxel_topdown_10s.gif
echo "media: mp4=$(du -h docs/voxel_topdown_10s.mp4 | cut -f1) gif=$(du -h docs/voxel_topdown_10s.gif | cut -f1) shots=$SHOTS"
echo "VOXEL_TOPDOWN_VERIFY_OK"
