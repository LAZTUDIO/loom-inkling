#!/bin/bash
# 停止 loom-serve。用 ps 精确取 PID，避免 pkill -f 匹配到自身命令行
set -uo pipefail
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"

pids=$(ps -eo pid,cmd | awk '/[l]oom-serve --model=/{print $1}')
if [ -z "$pids" ]; then
  echo "无 loom-serve 进程"
else
  for p in $pids; do kill "$p" 2>/dev/null && echo "killed $p"; done
  sleep 2
  for p in $pids; do kill -0 "$p" 2>/dev/null && kill -9 "$p" 2>/dev/null && echo "killed -9 $p"; done
fi
port_listening && echo "端口 $PORT 仍占用" || echo "端口 $PORT 已释放"
