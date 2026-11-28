#!/usr/bin/env python3
"""对比两个 GGUF 的张量名集合，判断 Loom kernel 能否加载某个权重。

Loom 的 kernel 按 parameter key / extent / dtype 校验权重，与文件名无关。
换权重前先跑本脚本：张量数量与命名一致才有机会加载成功。

用法:
    ./check-tensors.py 参数/a.gguf 参数/b.gguf [--show 20]
"""
import argparse
import sys


def names(path):
    from gguf import GGUFReader

    r = GGUFReader(path)
    return {t.name for t in r.tensors}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ref")
    ap.add_argument("target")
    ap.add_argument("--show", type=int, default=15)
    a = ap.parse_args()

    ref, tgt = names(a.ref), names(a.target)
    print(f"ref   {len(ref):4d} tensors  {a.ref}")
    print(f"target{len(tgt):4d} tensors  {a.target}")
    missing, extra = sorted(ref - tgt), sorted(tgt - ref)
    print(f"missing in target: {len(missing)}   extra in target: {len(extra)}")

    loop_ref = [n for n in ref if "loop" in n]
    print(f"loop-named tensors: ref={len(loop_ref)} target={len([n for n in tgt if 'loop' in n])}")
    for n in sorted(loop_ref)[: a.show]:
        print("  ", n)

    if missing:
        print(f"\n--- missing in target (first {a.show}) ---")
        for n in missing[: a.show]:
            print("  -", n)
    if extra:
        print(f"\n--- extra in target (first {a.show}) ---")
        for n in extra[: a.show]:
            print("  +", n)

    print("\nRESULT:", "TENSOR_MATCH" if not missing and not extra else "TENSOR_MISMATCH")
    return 0 if not missing and not extra else 1


if __name__ == "__main__":
    sys.exit(main())
