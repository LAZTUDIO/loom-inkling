#!/bin/bash
# xet 直链单连接只有 0.3 MB/s 左右，这里按字节区间 16 并发分段下载再拼回
# 用法: ./dl-parallel.sh <url> <输出文件> [并发数]
set -uo pipefail
. "$(cd "$(dirname "$0")" && pwd)/_common.sh"

URL="${1:?需要 URL}"
OUT="${2:?需要输出路径}"
N="${3:-16}"

mkdir -p "$(dirname "$OUT")"
# 先跟随重定向拿到 xet 的真实地址与总长度
LOC=$(curl -sSIL --max-time 30 "$URL" | tr -d '\r' | awk 'tolower($1)=="location:"{l=$2} END{print l}')
TOTAL=$(curl -sSIL --max-time 30 "${LOC:-$URL}" | tr -d '\r' | awk 'tolower($1)=="content-length:"{v=$2} END{print v}')
[ -z "${LOC:-}" ] && LOC="$URL"
[ -z "${TOTAL:-}" ] && { echo "无法取得 content-length" >&2; exit 1; }
echo "total=$TOTAL bytes, parts=$N, src=${LOC:0:80}..."

CHUNK=$(( (TOTAL + N - 1) / N ))
rm -f "$OUT".part*
pids=()
for i in $(seq 0 $((N-1))); do
  s=$((i*CHUNK)); e=$((s+CHUNK-1)); [ $e -ge $TOTAL ] && e=$((TOTAL-1))
  [ $s -ge $TOTAL ] && break
  curl -sSL --retry 5 --retry-delay 2 --max-time 28800 -r "$s-$e" "$LOC" -o "$OUT.part$i" &
  pids+=($!)
done
for p in "${pids[@]}"; do wait "$p" || { echo "分片失败 pid=$p" >&2; exit 1; }; done

: > "$OUT"
for i in $(seq 0 $((N-1))); do [ -f "$OUT.part$i" ] && cat "$OUT.part$i" >> "$OUT"; done
rm -f "$OUT".part*
got=$(stat -c%s "$OUT")
echo "size=$got  expect=$TOTAL"
[ "$got" = "$TOTAL" ] || { echo "长度不符" >&2; exit 1; }
sha256sum "$OUT"
