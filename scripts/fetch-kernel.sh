#!/bin/bash
# 从 HuggingFace（可换镜像）只拉 Loom kernel 包，跳过 16.4 GiB 权重
set -euo pipefail
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"

REPO="${LOOM_KERNEL_REPO:-loom-fun/unsloth-Inkling-2-Mini-loom}"
HF="${HF_ENDPOINT:-https://hf-mirror.com}"
BASE="$HF/$REPO/resolve/main"
DEST="${DEST:-$MODEL_ORIG}"

mkdir -p "$DEST/program" "$DEST/parameter"
FILES=(
  model.json model.json.lock model_depth1.json model_depth2.json model_depth3.json
  llm_config.json tokenizer.json info.json README.md REPORT.md reproduce.sh
  weights.loom draft_weights.loom head_weights.loom
  program/control.loom program/llm.loom program/prepare.loom program/service.loom
  program/storage.loom program/vision_control.loom program/vision_encoder.loom
  program/vision_prepare.loom program/vision_stages.loom
)
for f in "${FILES[@]}"; do
  mkdir -p "$DEST/$(dirname "$f")"
  curl -fL --retry 5 --retry-delay 2 --max-time 300 -sS "$BASE/$f" -o "$DEST/$f"
  printf "  %-38s %s bytes\n" "$f" "$(stat -c%s "$DEST/$f")"
done
echo "KERNEL_DONE  ->  $DEST"
