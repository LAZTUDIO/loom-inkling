#!/bin/bash
# 前台启动 loom-serve
# 环境变量: MODEL_DIR 模型目录（默认 Inkling-2-Mini）; PORT 监听端口（默认 8081）
#           POOL_BACKING 默认 fixed; 内存吃紧或报 RESOURCE_EXHAUSTED 时改 elastic
set -euo pipefail
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"

activate_venv
exec loom-serve \
  --model="$MODEL_DIR" \
  "--device=amdgpu://?completion_spin_ns=4294967295" \
  --pool_backing="${POOL_BACKING:-fixed}" \
  --parameter_mode=preload \
  --listen="127.0.0.1:$PORT"
