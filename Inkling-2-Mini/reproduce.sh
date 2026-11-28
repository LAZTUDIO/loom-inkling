#!/usr/bin/env bash
# Reproduce the performance numbers on this card (one measuring session set). This is a recipe, not an installer:
# it needs a Strix Halo (gfx1151) Linux box with hrx-loom 0.2.0, this package fetched with its weights, and the
# loom-skills loom-benchmark scripts (c4_steady.py with --mode wall). The raw per-run results of the published
# numbers are in raw/ (perf_loom.jsonl, c4_*.jsonl, sensors.jsonl, env.json, sampling.json, block.log, commands.txt).
set -euo pipefail
PKG=${PKG:?directory of this package fetched with loom-fetch (weights included)}
SCRIPTS=${SCRIPTS:?loom-skills skills/loom-benchmark/scripts}
OUT=${OUT:-./run}
PY=${PY:-python3}                         # a venv with hrx-loom 0.2.0, requests, numpy
# One cold server per phase, the card's flags, four cold sessions of three repeats each (raw/card_block.py):
"$PY" "$(dirname "$0")/raw/card_block.py" "$OUT" --pkg "$PKG" --scripts "$SCRIPTS" --sessions 4 --reps 3 --cool-c 60 --quiet-s 45 --cool-cap-s 480
# (one lock per session on a shared box: run it once per session with --sessions 1 --first N --tag TAG)
# Rows (all seeded T=1.0, top_p 1.0, top_k 0 = full vocabulary):
#   decode 300 tokens / 2k context 256 tokens / 32k context 128 tokens (drafting on, acceptance from loom-serve's counters)
#   prefill of 1k/2k/8k/16k/32k documents
#   prose/code/chat decode suites (300 tokens, acceptance per class)
#   4 streams: 4 concurrent requests, one prompt, 120 tokens each, seeds 42-45, wall time first request -> last token,
#   prefill included; drafting off (a deployment with draft_depth 0) and drafting on (the shipped default)
# The card tables come from make_info.py (loom-skills card/):
#   make_info.py perf --loom-jsonl $OUT/perf_loom.jsonl --c4-loom $OUT/c4_off.jsonl --c4-loom-drafted $OUT/c4_on.jsonl \
#       --environment $OUT/env.json --sampling $OUT/sampling.json --draft-depth 3 --source-kind machine ...
