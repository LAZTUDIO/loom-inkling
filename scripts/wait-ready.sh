#!/bin/bash
# 轮询 /v1/status 直到 ready 或 failed，默认最多等 480 s
set -uo pipefail
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"

TIMEOUT="${1:-480}"
STEP=10
for i in $(seq 1 $((TIMEOUT/STEP))); do
  reg=$(curl -sS --max-time 5 "$BASE_URL/v1/status" 2>/dev/null \
        | python3 -c 'import json,sys
try:
    d=json.load(sys.stdin); print(d["data"][0]["loom"]["registration"])
except Exception: print("?")' 2>/dev/null)
  echo "t+$((i*STEP))s reg=${reg:-?}"
  case "$reg" in
    ready)  echo "MODEL_READY"; exit 0 ;;
    failed) echo "LOAD_FAILED"; exit 1 ;;
  esac
  sleep "$STEP"
done
echo "TIMEOUT"
exit 1
