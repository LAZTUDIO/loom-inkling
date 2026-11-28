#!/bin/bash
# 校验 GGUF 权重的长度与 SHA256。缺文件只告警，不视为致命错误（可分步下载）
set -uo pipefail
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"

D="$PARAM_DIR"
declare -A EXPECT
# 文件名 -> "字节数 sha256"
EXPECT[Inkling-2-Mini-UD-Q4_K_XL.gguf]="17629760736 e64276656f072e9b2197a61723667cbdb71da66a716ffd966e572c21088f3cd3"
EXPECT[dspark-Inkling-2-Mini-Q8_0.gguf]="503889952 3da00cf7c31bbe5662b3c0d373ecf782d74d32ef43990acc158ce60c2add72e0"
EXPECT[mmproj-F16.gguf]="639348160 3bff75ffeb2d6e0371ba7bd42e30d26a7d98aea681fa44b03b5a20891cfa2c5f"
EXPECT[Inkling-2-Mini-CHiPS-Abliterated-UD-Q4_K_XL.gguf]="17629760736 97db43e8ef4bfec3b145f5b29bf285d9611d7bbea68917bc7effc0e6004a437f"

ok=1
for f in $(printf '%s\n' "${!EXPECT[@]}" | sort); do
  read -r size hash <<< "${EXPECT[$f]}"
  p="$D/$f"
  if [ ! -f "$p" ]; then echo "MISSING  $f"; ok=0; continue; fi
  actual_size=$(stat -c%s "$p")
  if [ "$actual_size" != "$size" ]; then echo "BADSIZE  $f  got=$actual_size want=$size"; ok=0; continue; fi
  printf "CHECKING %s (%s) ... " "$f" "$(du -h "$p" | cut -f1)"
  actual_hash=$(sha256sum "$p" | cut -d' ' -f1)
  if [ "$actual_hash" != "$hash" ]; then echo "BADHASH"; ok=0; else echo "OK"; fi
done
[ "$ok" = 1 ] && echo "ALL_WEIGHTS_OK" || echo "WEIGHTS_INCOMPLETE"
