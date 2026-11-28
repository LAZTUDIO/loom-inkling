#!/bin/bash
# 下载原版权重三件套：主权重 UD-Q4_K_XL + dspark 草稿模型 + mmproj 视觉投影
set -uo pipefail
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"

BASE="${WEIGHTS_BASE:-https://www.modelscope.cn/models/unsloth/Inkling-2-Mini-GGUF/resolve/master}"
D="$PARAM_DIR"
mkdir -p "$D"
FILES=(
  Inkling-2-Mini-UD-Q4_K_XL.gguf
  dspark-Inkling-2-Mini-Q8_0.gguf
  mmproj-F16.gguf
)
for f in "${FILES[@]}"; do
  echo "[$(date +%H:%M:%S)] START $f"
  curl -fL --retry 8 --retry-delay 3 --retry-all-errors -C - \
    --progress-bar --max-time 14400 "$BASE/$f" -o "$D/$f"
  rc=$?
  echo "[$(date +%H:%M:%S)] DONE  $f rc=$rc size=$(stat -c%s "$D/$f" 2>/dev/null || echo NA)"
  [ $rc -ne 0 ] && exit $rc
done
echo "DOWNLOAD_DONE"
