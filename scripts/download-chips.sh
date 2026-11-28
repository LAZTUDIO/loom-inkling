#!/bin/bash
# 下载 CHiPS abliterated 主权重（与 kernel 张量结构一致，见 docs/notes.md）
set -uo pipefail
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"

BASE="${CHIPS_BASE:-https://hf-mirror.com/Kujira/Inkling-2-Mini-CHiPS-Abliterated-GGUF/resolve/main}"
F="${CHIPS_FILE:-Inkling-2-Mini-CHiPS-Abliterated-UD-Q4_K_XL.gguf}"
D="$PARAM_DIR"
mkdir -p "$D"
echo "[$(date +%H:%M:%S)] START $F"
curl -fL --retry 10 --retry-delay 3 --retry-all-errors -C - \
  --progress-bar --max-time 28800 "$BASE/$F" -o "$D/$F"
rc=$?
echo "[$(date +%H:%M:%S)] DONE rc=$rc size=$(stat -c%s "$D/$F" 2>/dev/null || echo NA)"
[ $rc -ne 0 ] && exit $rc
sha256sum "$D/$F"
