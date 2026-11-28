#!/bin/bash
# 升级 hrx-loom 前备份 venv、pip 清单、模型配置
# 回滚: rm -rf .venv && cp -a .venv.bak-<TS> .venv
set -euo pipefail
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"

cd "$LOOM_ROOT"
TS=$(date +%Y%m%d-%H%M%S)

echo "[1] 备份 venv ..."
cp -a .venv ".venv.bak-$TS"
echo "    .venv.bak-$TS ($(du -sh ".venv.bak-$TS" | cut -f1))"

echo "[2] 记录 pip freeze ..."
activate_venv
python -m pip freeze > "pip-freeze-$TS.txt"

echo "[3] 备份模型配置 ..."
for d in Inkling-2-Mini Inkling-2-Mini-CHiPS; do
  [ -d "$LOOM_ROOT/$d" ] || continue
  for f in llm_config.json model.json; do
    [ -f "$LOOM_ROOT/$d/$f" ] && cp "$LOOM_ROOT/$d/$f" "$LOOM_ROOT/$d/$f.bak-$TS"
  done
done

echo "[4] 当前版本:"
python -m pip show hrx-loom 2>/dev/null | grep -E '^(Name|Version)' || echo "    hrx-loom 未安装"
echo "完成。备份标记 $TS"
