#!/usr/bin/env python3
"""Prefill 速度测试。每个长度用随机单词序列构造 prompt，避免命中 prefix cache
（同一 prompt 第二次请求会直接复用 KV，测出来是假数据）。

max_tokens 固定为 1，只测首 token 前的时间。每个长度跑 4 次，丢弃首次 warmup。

用法:
    ./bench-prefill.py
    ./bench-prefill.py --lengths 2048,8192 --runs 4
"""
import argparse
import json
import os
import random
import statistics
import time
import urllib.request
from pathlib import Path

ROOT = Path(os.environ.get("LOOM_ROOT") or Path(__file__).resolve().parent.parent)
WORDS = [
    "alpha", "beta", "gamma", "delta", "epsilon", "zeta", "eta", "theta", "kappa",
    "lambda", "sigma", "omega", "quantum", "vector", "matrix", "tensor", "kernel",
    "cache", "token", "stream",
]


def make_prompt(tk, target, seed_salt):
    rnd = random.Random(target * 7919 + seed_salt)
    text = " ".join(rnd.choice(WORDS) for _ in range(target * 2))
    ids = tk.encode(text).ids
    return tk.decode(ids[:target]) + "\nQ: answer yes"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", default="http://127.0.0.1:8081")
    ap.add_argument("--model", default="Inkling-2-Mini")
    ap.add_argument("--tokenizer", default=str(ROOT / "Inkling-2-Mini" / "tokenizer.json"))
    ap.add_argument("--lengths", default="1024,2048,4096,8192")
    ap.add_argument("--runs", type=int, default=4)
    a = ap.parse_args()

    from tokenizers import Tokenizer

    tk = Tokenizer.from_file(a.tokenizer)
    url = a.url.rstrip("/") + "/v1/chat/completions"
    print(f"endpoint={url} tokenizer={a.tokenizer} runs={a.runs}\n")

    for target in [int(x) for x in a.lengths.split(",")]:
        vals, pin = [], 0
        for i in range(a.runs):
            payload = {
                "model": a.model,
                "messages": [{"role": "user", "content": make_prompt(tk, target, int(time.time() * 1000) % 100000 + i)}],
                "max_tokens": 1,
                "temperature": 0.0,
                "chat_template_kwargs": {"enable_thinking": False},
            }
            req = urllib.request.Request(
                url, data=json.dumps(payload).encode(), headers={"Content-Type": "application/json"}
            )
            t0 = time.perf_counter()
            with urllib.request.urlopen(req, timeout=300) as r:
                body = json.load(r)
            dt = time.perf_counter() - t0
            pin = body.get("usage", {}).get("prompt_tokens", 0)
            vals.append(dt)
            print(f"  {target}tok run{i}: dt={dt:.3f}s pin={pin}", flush=True)
        med = statistics.median(vals[1:]) if len(vals) > 1 else vals[0]
        print(f"  => {target}tok ({pin} actual): TTFT {med:.3f}s = {pin/med:.0f} tok/s\n", flush=True)


if __name__ == "__main__":
    main()
