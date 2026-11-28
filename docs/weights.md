# GGUF 权重与 kernel 包

## 权重清单

主权重 17,629,760,736 B（16.42 GiB），三件套合计约 17.63 GiB。

| 文件 | 量化 | 字节 | SHA256 | 来源 | 用途 |
|---|---|---|---|---|---|
| `Inkling-2-Mini-UD-Q4_K_XL.gguf` | UD-Q4_K_XL | 17,629,760,736 | `e64276656f072e9b…88f3cd3` | `unsloth/Inkling-2-Mini-GGUF` @ `8078d149` | 主权重 |
| `dspark-Inkling-2-Mini-Q8_0.gguf` | Q8_0 | 503,889,952 | `3da00cf7c31bbe56…2add72e0` | 同上 | DFlash 草稿模型（depth 3） |
| `mmproj-F16.gguf` | F16 | 639,348,160 | `3bff75ffeb2d6e03…cfa2c5f` | 同上 | 视觉投影（图生文） |
| `Inkling-2-Mini-CHiPS-Abliterated-UD-Q4_K_XL.gguf` | UD-Q4_K_XL | 17,629,760,736 | `97db43e8ef4bfec3…004a437f` | `Kujira/Inkling-2-Mini-CHiPS-Abliterated-GGUF` | 主权重（去审查版） |
| `Inkling-2-Mini-Heretic-UD-Q4_K_XL.gguf` | UD-Q4_K_XL | 17,629,759,456 | 未记录 | `JoaoZaokk/…-Heretic` | 仅存档，张量结构不兼容 |

完整 SHA256 见 `scripts/check-weights.sh`。校验：

```bash
./scripts/check-weights.sh
```

下载地址：原版三件套走 ModelScope（`scripts/download-weights.sh`），CHiPS 走 HF 镜像（`scripts/download-chips.sh`）。

## 模型配置要点

`Inkling-2-Mini/llm_config.json` 中与本机性能直接相关的字段：

| 字段 | 值 | 说明 |
|---|---|---|
| `arch` | `inkling2_loop` | 循环深度架构，`n_phys=24` / `n_passes=3` |
| `layers` | 48 | 物理层 24，循环 3 遍 |
| `hidden` / `ffn` | 2304 / 1152 | |
| `context_length` | 1,048,576 | 上游声明 1M |
| `moe` | 128 experts / 8 active | SiTU 激活 |
| `sliding_window` | 1024，21 层 | 其余 27 层全注意力 |
| `draft` | `dflash`，depth 3 | 草稿模型 3 层 |
| `sampling` | T=1.0 / top_p=1.0 / top_k=0 | 上游默认全词表采样 |
| `thinking_default` | `true` | 测速必须显式关闭 |

## kernel 包

`loom-fun/unsloth-Inkling-2-Mini-loom`（schema `loom-card/3`）。共 12 个 `.loom` 文件，合计 9,921,515 B：

| 文件 | 字节 | 作用 |
|---|---|---|
| `program/llm.loom` | 9,173,055 | 主干计算图 |
| `program/vision_encoder.loom` | 295,912 | 视觉编码 |
| `program/control.loom` | 269,767 | 会话与采样控制 |
| `weights.loom` | 103,772 | 权重加载布局 |
| `program/service.loom` | 26,042 | 服务层 |
| `program/prepare.loom` | 19,700 | 预填充 |
| `program/storage.loom` | 12,748 | KV 存储 |
| `program/vision_control.loom` | 8,539 | 视觉控制 |
| `draft_weights.loom` | 5,414 | 草稿权重布局 |
| `head_weights.loom` | 3,846 | 输出头布局 |
| `program/vision_prepare.loom` | 1,804 | 视觉预填充 |
| `program/vision_stages.loom` | 916 | 视觉阶段 |

`.loom` 是 Loom IR 文本，不是预编译二进制。`loom-serve` 启动时针对目标设备 JIT 编译为 HSACO，实测单文件 1~15 ms。因此同一个包不能跨架构直接搬用，见 `notes.md`。

拉取：

```bash
./scripts/fetch-kernel.sh            # 默认 hf-mirror.com
HF_ENDPOINT=https://huggingface.co ./scripts/fetch-kernel.sh
```
