#!/usr/bin/env bash
# 像素呼吸实验室 · 一键验收（真实 GPU headful；HEADLESS=1 可无显示回归）
set -uo pipefail
cd "$(dirname "$0")"
node tools/verify.cjs
status=$?
if [ "${HEADLESS:-0}" = "1" ]; then
  exit $status
fi
node tools/perf.cjs
exit $status
