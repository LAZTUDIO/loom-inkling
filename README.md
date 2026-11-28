# Inkling-2-Mini on AMD Loom

在 Ryzen AI Max+ 395（Strix Halo / gfx1151）上用 [AMD Loom](https://github.com/ROCm/hrx-system) 推理引擎运行 Thinking Machines Lab 的 Inkling-2-Mini，包含原版与 abliterated 两套权重的部署、测速与兼容性验证。

本仓库只有脚本、模型元数据与测量记录，**不含** GGUF 权重（17.63 GiB）与 `.loom` kernel 程序（9.46 MiB），两者需从各自上游单独获取。

## 结论摘要

| 项目 | 数值 |
|---|---|
| 解码速度（代码生成，256 token） | 64.7 tok/s（原版）/ 70.1 tok/s（CHiPS） |
| 解码速度（数学推理，184 token） | 67.6 / 80.7 tok/s |
| 4 并发聚合吞吐 | 155.1 / 155.3 tok/s |
| prefill 8k | 2538 / 2543 tok/s |
| kernel 兼容判据 | GGUF 张量名集合完全一致（744 vs 744） |

同机型、同模型的上游 llama.cpp 基线为解码 15.7 tok/s、prefill 8k 241.5 tok/s。

## 环境基线

| 项 | 值 |
|---|---|
| 主机 | 联想百应 NUC，Ryzen AI Max+ 395，128 GiB 统一内存 |
| GPU | Radeon 8060S，gfx1151，RDNA3.5，228 GB/s 带宽 |
| 系统 | Ubuntu 26.04，kernel 7.x |
| 引擎 | `hrx-loom[hf]==0.3.0`（commit `e2c41a72`），0.2.0 亦可用 |
| Python | 3.14，venv 置于仓库根 `.venv/` |
| kernel 包 | `loom-fun/unsloth-Inkling-2-Mini-loom`，schema `loom-card/3` |
| 模型 | `unsloth/Inkling-2-Mini-GGUF` @ `8078d149`，UD-Q4_K_XL |

Loom 与通用引擎的区别：模型优化以 `.loom` 程序（Loom IR 文本）随模型包分发，`loom-serve` 启动时对目标设备 JIT 编译（单文件 1~15 ms）。kernel 按张量结构校验权重，因此**一份 kernel 只能配结构相同的权重**。

## 快速开始

```bash
git clone <this-repo> ~/loom-inkling && cd ~/loom-inkling
python3 -m venv .venv && . .venv/bin/activate
pip install "hrx-loom[hf]==0.3.0" tokenizers gguf

./scripts/fetch-kernel.sh        # kernel 包，约 10 MiB
./scripts/download-weights.sh    # 主权重 + 草稿 + mmproj，约 17.6 GiB
./scripts/check-weights.sh       # 长度与 SHA256

./scripts/start-bg.sh            # 后台启动，日志 serve.log
./scripts/wait-ready.sh          # 轮询直到 ready
./scripts/bench-decode.py        # decode + 4 并发
./scripts/bench-prefill.py       # prefill 1k~8k
./scripts/stop.sh
```

切换到 abliterated 权重：

```bash
./scripts/download-chips.sh
./scripts/create-chips-model.sh
MODEL_DIR=$PWD/Inkling-2-Mini-CHiPS ./scripts/start-bg.sh
```

服务默认监听 `127.0.0.1:8081`，接口兼容 OpenAI `/v1/chat/completions`。端口用 `PORT` 覆盖。

## 目录结构

```
scripts/
  fetch-kernel.sh            从 HF 镜像逐文件拉 kernel，跳过权重
  download-weights.sh        原版三件套（ModelScope）
  download-chips.sh          CHiPS abliterated 主权重（HF 镜像）
  dl-parallel.sh             xet 直链 16 并发分段下载
  check-weights.sh           长度 + SHA256 校验
  create-chips-model.sh      建 CHiPS 独立模型目录（硬链接共享 kernel）
  start.sh / start-bg.sh / stop.sh / restart.sh / status.sh / wait-ready.sh
  bench-decode.py            四类 prompt 解码 + 4 并发
  bench-prefill.py           随机内容 prefill，避开 prefix cache
  check-tensors.py           对比两个 GGUF 的张量名集合
  verify.sh                  起服务→等 ready→测速→停服务
  backup-before-upgrade.sh   升级前备份 venv 与配置
docs/
  weights.md                 权重与 kernel 包清单、SHA256、模型参数
  benchmarks.md              测量方法、完整数据、与上游数值的差异说明
  notes.md                   部署记录与问题清单
Inkling-2-Mini/              原版模型目录（元数据 + program/ 占位）
Inkling-2-Mini-CHiPS/        CHiPS 模型目录（仅 config 与 card 独立）
```

两个模型目录中只保留 `model.json`、`llm_config.json`、`model_depth*.json`、`info.json`、tokenizer 与上游模型卡。`program/*.loom` 与 `parameter/*.gguf` 由上述脚本补齐。

## 实测数据

| 场景 | 原版 0.2.0 | CHiPS 0.2.0 | CHiPS 0.3.0 |
|---|---|---|---|
| short（44 token） | 67.0 | 76.2 | 75.8 |
| code（256 token） | 64.7 | 70.1 | 70.4 |
| math（184 token） | 67.6 | 80.7 | 80.9 |
| prose（256 token） | 51.6 | 51.7 | — |
| 4 并发聚合 | 155.1 | 155.3 | — |
| prefill 8k | 2538 | 2543 | — |

单位 tok/s。测量条件、原始日志与口径差异见 [docs/benchmarks.md](docs/benchmarks.md)。

上游模型卡在同机型上给出 decode 54.2 tok/s，与本表不可直接比较：上游按 4 个 session 取中位并做冷启动门限，本表为连续请求的单次计时。

## 关键发现

1. **kernel 绑定张量结构，不绑文件名**。硬链接改名可加载；架构版本不同的权重要么缺张量要么改名，直接失败。换权重前跑 `check-tensors.py`。
2. **软链接不可用**，loader 不解析 symlink，共享权重必须硬链接。
3. **可用内存需 ≥ 约 85 GiB**。`--parameter_mode=preload` 整体读入 17.63 GiB 权重，低于门槛报 `RESOURCE_EXHAUSTED`。
4. **thinking 默认为开**，测速须显式关闭，否则 128 token 预算被推理过程吃满。
5. **RDNA2 及更早无原生编译路径**，只能走 SPIR-V/Vulkan，且 12 GB 显存装不下 Q4_K_XL。
6. **版本兼容**：0.2.0 与 0.3.0 加载同一 kernel 包，性能无差异。

完整条目见 [docs/notes.md](docs/notes.md)。

## 许可与出处

- Loom 引擎：`ROCm/hrx-system`，Apache-2.0 WITH LLVM-exception，tech preview 组件。
- kernel 包：`loom-fun/unsloth-Inkling-2-Mini-loom`，Apache-2.0。
- 模型：`unsloth/Inkling-2-Mini-GGUF`、`Kujira/Inkling-2-Mini-CHiPS-Abliterated-GGUF`。
- 本仓库脚本与文档：LAZTUDIO。

LAZTUDIO · 2026-11-28
