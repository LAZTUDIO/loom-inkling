#!/bin/bash
# 回归验证：后台起服务 -> 等 ready -> 跑快速解码测试 -> 停服务
# 用于升级 hrx-loom 或换权重后确认没有性能回退
set -uo pipefail
S="$(cd "$(dirname "$0")" && pwd)"
. "$S/_common.sh"

LOG="$LOOM_ROOT/verify.log"
exec > >(tee -a "$LOG") 2>&1
echo "=== [$(date '+%F %T')] VERIFY START  model=$MODEL_DIR ==="

if port_listening; then
  echo "端口 $PORT 已被占用，先停掉现有实例" >&2
  exit 1
fi

"$S/start-bg.sh"
if ! "$S/wait-ready.sh" "${WAIT_TIMEOUT:-480}"; then
  echo "加载失败，最后 10 行日志："
  tail -10 "$LOOM_ROOT/serve.log"
  "$S/stop.sh"
  exit 1
fi

python3 "$S/bench-decode.py" --url "$BASE_URL" --runs 2 --quick

"$S/stop.sh"
echo "=== [$(date '+%F %T')] VERIFY DONE ==="
