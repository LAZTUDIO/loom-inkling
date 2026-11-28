#!/bin/bash
# 重启 loom-serve（改配置后使用）
set -euo pipefail
S="$(cd "$(dirname "$0")" && pwd)"
"$S/stop.sh"
sleep 2
"$S/start-bg.sh"
