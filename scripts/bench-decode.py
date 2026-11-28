#!/usr/bin/env python3
"""解码速度测试：四类 prompt 各跑 N 次取中位数，末尾跑 4 并发聚合。

默认关闭 thinking。Loom 的 thinking 默认为开，128 token 的预算会被推理过程吃光，
200 token 以下的输出基本测不到稳态速度。

用法:
    ./bench-decode.py                    # 3 次/类 + 4 并发
    ./bench-decode.py --runs 2 --quick   # 只测 3 类，2 次/类，不测并发
    ./bench-decode.py --url http://127.0.0.1:8081 --model Inkling-2-Mini
"""
import argparse
import concurrent.futures
import json
import statistics
import time
import urllib.request

CASES = [
    ("short", "Say hello in one sentence."),
    ("code", "Write a Python function that checks if a string is a palindrome."),
    ("math", "Solve step by step: what is 17 * 23?"),
    ("prose", "Tell me a short story about a robot."),
]


def post(url, payload, timeout=600):
    req = urllib.request.Request(
        url, data=json.dumps(payload).encode(), headers={"Content-Type": "application/json"}
    )
    t0 = time.perf_counter()
    with urllib.request.urlopen(req, timeout=timeout) as r:
        body = json.load(r)
    return time.perf_counter() - t0, body.get("usage", {})


def served_model(base):
    try:
        with urllib.request.urlopen(base + "/v1/models", timeout=10) as r:
            d = json.load(r)
        items = d.get("data") or d.get("models") or []
        if items:
            return items[0].get("id") or items[0].get("name")
    except Exception:
        pass
    return "Inkling-2-Mini"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", default="http://127.0.0.1:8081")
    ap.add_argument("--model", default=None)
    ap.add_argument("--runs", type=int, default=3)
    ap.add_argument("--max-tokens", type=int, default=256)
    ap.add_argument("--quick", action="store_true", help="省掉 prose 与并发测试")
    a = ap.parse_args()

    url = a.url.rstrip("/") + "/v1/chat/completions"
    model = a.model or served_model(a.url.rstrip("/"))
    print(f"endpoint={url} model={model} runs={a.runs} thinking=off\n")

    def call(prompt, max_tokens=None):
        payload = {
            "model": model,
            "messages": [{"role": "user", "content": prompt}],
            "max_tokens": max_tokens or a.max_tokens,
            "temperature": 0.0,
            "chat_template_kwargs": {"enable_thinking": False},
        }
        dt, usage = post(url, payload)
        out = usage.get("completion_tokens", 0)
        return dt, out, usage.get("prompt_tokens", 0)

    cases = CASES[:3] if a.quick else CASES
    for name, prompt in cases:
        vals = []
        for i in range(a.runs):
            dt, out, _ = call(prompt)
            vals.append(out / dt if dt else 0)
            print(f"{name:6s} run{i}: {dt:6.2f}s out={out:4d} tok/s={out/dt:6.1f}", flush=True)
        print(f"  -> median {statistics.median(vals):.1f} tok/s\n", flush=True)

    if not a.quick:
        prompt = CASES[1][1]
        t0 = time.perf_counter()
        with concurrent.futures.ThreadPoolExecutor(max_workers=4) as ex:
            rs = list(ex.map(lambda _: call(prompt), range(4)))
        dt = time.perf_counter() - t0
        total = sum(r[1] for r in rs)
        print(f"4-stream aggregate: {dt:.2f}s total_out={total} tok/s={total/dt:.1f}")


if __name__ == "__main__":
    main()
