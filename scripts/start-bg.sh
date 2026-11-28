#!/bin/bash
# 后台启动，日志写 $LOOM_ROOT/serve.log
set -euo pipefail
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"

if port_listening; then
  echo "端口 $PORT 已在监听，进程未启动" >&2
  exit 1
fi
nohup "$LOOM_ROOT/scripts/start.sh" > "$LOOM_ROOT/serve.log" 2>&1 &
echo "PID=$!"
