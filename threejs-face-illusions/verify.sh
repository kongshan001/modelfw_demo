#!/usr/bin/env bash
# 谁在看着你？· 一键验收
# 启动本地静态服务器 → Playwright 真实 GPU 验收 → 截图 / MP4 / GIF。
# 依赖：python3、node、ffmpeg/ffprobe、Playwright（默认 ~/node_modules/playwright）。
set -euo pipefail
cd "$(dirname "$0")"

PORT="${PORT:-8776}"
SERVER_LOG="${TMPDIR:-/tmp}/face-illusions-server.log"

python3 -m http.server "$PORT" --bind 127.0.0.1 >"$SERVER_LOG" 2>&1 &
SERVER_PID=$!
cleanup() {
  kill "$SERVER_PID" 2>/dev/null || true
  wait "$SERVER_PID" 2>/dev/null || true
}
trap cleanup EXIT

for _ in $(seq 1 30); do
  if curl -fsS "http://127.0.0.1:${PORT}/" >/dev/null 2>&1; then
    break
  fi
  sleep 0.2
done

DEMO_URL="http://127.0.0.1:${PORT}/" node tools/verify.cjs
