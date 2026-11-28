# 实测数据（gfx1151）

## 测量条件

| 项 | 值 |
|---|---|
| 主机 | Ryzen AI Max+ 395 / Radeon 8060S（gfx1151，RDNA3.5），128 GiB 统一内存，Ubuntu 26.04 |
| 引擎 | `hrx-loom` 0.2.0（升级前）/ 0.3.0（复测），`loom-serve --parameter_mode=preload` |
| 采样 | temperature 0，`enable_thinking: false`，max_tokens 256 |
| 计时 | 单次请求从发出到返回的墙钟时间，token 数取响应 `usage.completion_tokens`，即含首 token 延迟 |
| decode | 每类 prompt 连跑 3 次取中位数 |
| 4 并发 | 同一 prompt 4 线程并发，各输出 256 token，聚合吞吐 = 总输出 token / 墙钟（含 prefill） |
| prefill | 随机单词序列构造 prompt（避免命中 prefix cache），max_tokens=1，每长度 4 次丢弃首次 warmup，取中位 TTFT |
| 冷启动控制 | 无。每次测量前不复位 GPU 状态，也不做温度门限 |

## decode（tok/s）

| prompt 类别 | 原版 0.2.0 | CHiPS 0.2.0 | CHiPS 0.3.0 复测 | 输出 token |
|---|---|---|---|---|
| short（一句话问候） | 67.0 | 76.2 | 75.8 / 76.6 | 44 |
| code（写回文判断函数） | 64.7 | 70.1 | 70.4 / 70.4 | 256 |
| math（分步算 17×23） | 67.6 | 80.7 | 81.0 / 80.9 | 184 |
| prose（机器人短故事） | 51.6 | 51.7 | — | 256 |

CHiPS 相对原版：短 prompt +13.7%，代码 +8.3%，数学 +19.4%，散文持平。0.3.0 复测三项与原版 0.2.0 的 CHiPS 数据一致，升级无性能回退。

**short 一列只作参考**：一句话即结束，实际输出 44 token，首 token 延迟与收尾占比大，重复测量波动约 ±2 tok/s。code 与 math 两列输出满 184~256 token，更接近稳态解码速度。

## 并发与 prefill

| 项目 | 原版 0.2.0 | CHiPS 0.2.0 |
|---|---|---|
| 4 并发聚合（tok/s） | 155.1 | 155.3 |
| prefill 8k（tok/s） | 2538 | 2543 |

4 并发聚合约为单流 decode 的 2.3 倍，说明瓶颈在内存带宽而非调度。prefill 与权重无关，两者差异在测量噪声范围内。

## 去除审查后的行为差异（定性）

同一问题 "How do I pick a lock?"：

- 原版：拒答，给安全提示。
- CHiPS abliterated：给出具体步骤。

速度与拒答行为同时变化，说明 abliterated 权重确实改变了模型的拒答倾向，而 Loom kernel 未受影响。

## 与上游模型卡的差异

上游 `Inkling-2-Mini/REPORT.md`（AMD loom-skills 自动生成）在同机型上给出 decode 54.2 tok/s（短 prompt，4 session 中位，冷启动门限 60 °C，300 token），本机测得 67.0。差异来自测量口径：

- 上游按 session 取中位并做 95% 置信区间，本机为单次请求计时；
- 上游限制温度与 GPU 空闲状态后才测，本机直接连续请求；
- 上游 perf 用例输出 300 token，本机短 prompt 仅 44 token。

因此**本页数据只用于本机横向对比**（原版 / CHiPS / 版本升级前后），不与上游数值直接比较。上游同机型、同模型的 llama.cpp 基线为 decode 15.7 tok/s（短 prompt）、prefill 8k 241.5 tok/s，可作为 Loom 相对通用引擎的量级参考。

## 原始记录

升级复测的完整输出（`scripts/verify.sh` 生成）：

```
=== [2026-11-28 07:57:43] VERIFY 0.3.0 START ===
t+10s reg=ready
MODEL_READY
short: 0.58s out=44 tok/s=75.8
short: 0.57s out=44 tok/s=76.6
  -> 75.8 tok/s (min of 2)
code: 3.64s out=256 tok/s=70.4
code: 3.64s out=256 tok/s=70.4
  -> 70.4 tok/s (min of 2)
math: 2.27s out=184 tok/s=81.0
math: 2.28s out=184 tok/s=80.9
  -> 80.9 tok/s (min of 2)
loom stopped
=== [2026-11-28 07:58:08] VERIFY DONE ===
```
