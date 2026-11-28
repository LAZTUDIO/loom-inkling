#!/bin/bash
# 建 CHiPS 独立模型目录：kernel 程序与草稿/mmproj 权重硬链接共享，config 与 card 独立指向 CHiPS 主权重
# 这样原版目录保持不动，两套权重可分别启动
set -euo pipefail
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"

SRC="${SRC:-$MODEL_ORIG}"
DST="${DST:-$MODEL_CHIPS}"
MAIN="Inkling-2-Mini-CHiPS-Abliterated-UD-Q4_K_XL.gguf"

[ -f "$SRC/parameter/$MAIN" ] || { echo "缺少 $SRC/parameter/$MAIN，先跑 download-chips.sh" >&2; exit 1; }
[ -f "$SRC/program/llm.loom" ] || { echo "缺少 $SRC/program/llm.loom，先跑 fetch-kernel.sh" >&2; exit 1; }

mkdir -p "$DST/program" "$DST/parameter"
for f in weights.loom draft_weights.loom head_weights.loom info.json \
         model_depth1.json model_depth2.json model_depth3.json \
         README.md REPORT.md reproduce.sh tokenizer.json; do
  [ -f "$SRC/$f" ] && ln -f "$SRC/$f" "$DST/$f"
done
for f in "$SRC"/program/*.loom; do ln -f "$f" "$DST/program/$(basename "$f")"; done
echo "[1] programs linked: $(ls "$DST/program" | wc -l)"

ln -f "$SRC/parameter/$MAIN" "$DST/parameter/"
for f in dspark-Inkling-2-Mini-Q8_0.gguf mmproj-F16.gguf; do
  [ -f "$SRC/parameter/$f" ] && ln -f "$SRC/parameter/$f" "$DST/parameter/"
done
echo "[2] weights linked: $(ls "$DST/parameter" | wc -l)"

python3 - "$SRC" "$DST" "$MAIN" <<'PY'
import json, sys
src, dst, main = sys.argv[1], sys.argv[2], sys.argv[3]
c = json.load(open(src + "/llm_config.json"))
c["gguf"] = main
json.dump(c, open(dst + "/llm_config.json", "w"), indent=1)
m = json.load(open(src + "/model.json"))
m["model"]["name"] = "Inkling-2-Mini-CHiPS-Abliterated (Loom port, GGUF)"
f = m["variants"]["gguf"]["services"]["chat"]["parameters"]["model"]["files"][0]
f["path"] = "parameter/" + main
f["origin"] = "@checkpoint/" + main
json.dump(m, open(dst + "/model.json", "w"), indent=1)
print("[3] llm_config.gguf =", c["gguf"])
print("[3] model.json path =", f["path"])
PY

echo "[4] model.json: $([ -f "$DST/model.json" ] && echo yes || echo no)"
echo "[4] 目录占用（硬链接不重复计费）: $(du -sh "$DST" | cut -f1)"
