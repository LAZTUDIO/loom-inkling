#!/bin/bash
# 查询 /v1/status 的 registration 与 phase
set -uo pipefail
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"

tmp=$(mktemp)
curl -sS --max-time 8 "$BASE_URL/v1/status" -o "$tmp" 2>/dev/null
python3 - "$tmp" <<'PY'
import json, sys
try:
    d = json.load(open(sys.argv[1]))
    x = d["data"][0]["loom"]
    print("reg:", x["registration"], "phase:", x["status"]["phase"], "err:", x.get("error"))
    print("params:", x.get("parameters"))
except Exception as e:
    print("ERR", e)
PY
rm -f "$tmp"
