#!/usr/bin/env bash
# Rolling Rush — static server + Playwright acceptance + media evidence.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORT="${PORT:-8765}"
HTTP_LOG="${TMPDIR:-/tmp}/rolling-rush-verify-http.log"

command -v node >/dev/null || { echo "node is required"; exit 2; }
command -v python3 >/dev/null || { echo "python3 is required"; exit 2; }
command -v ffmpeg >/dev/null || { echo "ffmpeg is required"; exit 2; }
command -v ffprobe >/dev/null || { echo "ffprobe is required"; exit 2; }

if [ -z "${PLAYWRIGHT_MODULE:-}" ]; then
  for candidate in \
    "${HOME:-}/node_modules/playwright" \
    "$ROOT/node_modules/playwright" \
    "$(pwd)/node_modules/playwright"; do
    if [ -d "$candidate" ]; then export PLAYWRIGHT_MODULE="$candidate"; break; fi
  done
fi
if [ -z "${PLAYWRIGHT_MODULE:-}" ]; then
  echo "Playwright not found. Run: npm i playwright  (or set PLAYWRIGHT_MODULE)"
  exit 2
fi

SERVER_PID=""
cleanup() {
  if [ -n "$SERVER_PID" ]; then
    kill "$SERVER_PID" 2>/dev/null || true
    wait "$SERVER_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT

if curl -fsS "http://127.0.0.1:${PORT}/" >/dev/null 2>&1; then
  echo "Using existing server on port ${PORT}"
else
  python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$ROOT" >"$HTTP_LOG" 2>&1 &
  SERVER_PID=$!
  ready=0
  for _ in $(seq 1 80); do
    if curl -fsS "http://127.0.0.1:${PORT}/" >/dev/null 2>&1; then ready=1; break; fi
    sleep 0.1
  done
  if [ "$ready" != "1" ]; then
    echo "HTTP server did not start; see $HTTP_LOG"
    exit 3
  fi
fi

set +e
DEMO_URL="http://127.0.0.1:${PORT}/" node "$ROOT/tools/verify.cjs"
STATUS=$?
set -e

echo
if [ "$STATUS" != "0" ]; then
  echo "ROLLING_RUSH_VERIFY: FAIL (see shots/verify-report.json)"
  exit "$STATUS"
fi

set +e
python3 - "$ROOT" <<'PY'
import json, os, sys
root = sys.argv[1]
report = json.load(open(os.path.join(root, 'shots', 'verify-report.json')))
bad = [name for name, c in report.get('checks', {}).items() if not c.get('ok')]
shots = [s for s in report.get('screenshots', []) if s['width'] == 1920 and s['height'] == 1080]
video = report.get('video', {}).get('mp4', {})
gif = report.get('video', {}).get('gif', {})
print(f"checks: {len(report['checks'])}; failures: {len(bad)}")
print(f"screenshots 1920x1080: {len(shots)}")
print(f"mp4: {video.get('width')}x{video.get('height')} {video.get('duration')}s {video.get('bytes', 0)//1024} KiB")
print(f"gif: {gif.get('width')}x{gif.get('height')} {gif.get('duration')}s {gif.get('bytes', 0)//1024} KiB")
print(f"gpu: {report.get('gpu')}; three r{report.get('threeRevision')}")
if bad:
    print('FAILED CHECKS:', ', '.join(bad))
    sys.exit(1)
PY
ARTIFACTS=$?
set -e
if [ "$ARTIFACTS" != "0" ]; then
  echo "ROLLING_RUSH_VERIFY: FAIL"
  exit 1
fi
echo "ROLLING_RUSH_VERIFY_OK"
