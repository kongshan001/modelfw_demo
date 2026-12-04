#!/usr/bin/env bash
# 一键验收：静态服务器 → Playwright（截图/性能/MP4/GIF）→ 像素差异报告
set -euo pipefail
cd "$(dirname "$0")"
PORT="${PORT:-8792}"
python3 -m http.server "$PORT" >/tmp/lighting-layers-server.log 2>&1 &
SERVER_PID=$!
trap 'kill "$SERVER_PID" 2>/dev/null || true' EXIT
sleep 1
DEMO_URL="http://127.0.0.1:${PORT}/" node tools/verify.cjs
python3 tools/image_diff.py
