# 公共环境变量。所有脚本 source 本文件，仓库位置由脚本自身路径推导，不写死绝对路径。
# shellcheck shell=bash

LOOM_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MODEL_ORIG="$LOOM_ROOT/Inkling-2-Mini"
MODEL_CHIPS="$LOOM_ROOT/Inkling-2-Mini-CHiPS"
PARAM_DIR="$MODEL_ORIG/parameter"
VENV="$LOOM_ROOT/.venv"
PORT="${PORT:-8081}"
BASE_URL="http://127.0.0.1:$PORT"

# 启动时加载的模型目录，默认原版权重；MODEL_DIR 可覆盖
MODEL_DIR="${MODEL_DIR:-$MODEL_ORIG}"

activate_venv() {
  if [ -f "$VENV/bin/activate" ]; then
    # shellcheck disable=SC1091
    . "$VENV/bin/activate"
  else
    echo "warning: $VENV 不存在，使用系统 python" >&2
  fi
}

port_listening() {
  ss -ltn 2>/dev/null | grep -q ":$PORT "
}
