# 部署记录与问题清单

## 1. kernel 绑定张量结构，不绑定文件名

Loom 按 parameter key、extent、dtype 校验权重，与 GGUF 文件名无关。实测把 `Inkling-2-Mini-UD-Q4_K_XL.gguf` 用硬链接改名后仍能加载。

反向验证：`JoaoZaokk` 的 Heretic 版权重加载失败，报

```
no parameter found in index with key 'blk.6.loop_msg_query.weight'
```

用 `scripts/check-tensors.py` 对比张量集合，原版 744 个、Heretic 744 个，但 Heretic 缺 156 个 `loop_*_ctrl_*` 张量、多出 146 个改名的张量，属于架构版本不同，与量化方式无关。CHiPS 版为 744 vs 744、缺失 0、多出 0，加载正常。

结论：换权重前先跑 `check-tensors.py`，比对结果不为 `TENSOR_MATCH` 就不要试。

## 2. 软链接不可用

loader 不解析 symlink，软链指向的权重会报 `unable to open file`。共享权重必须用硬链接（同一文件系统内 `ln -f`）或真实文件。`scripts/create-chips-model.sh` 即用硬链接，17.63 GiB 权重只占一份空间。

## 3. 内存门槛约 85 GiB 可用

`--parameter_mode=preload` 会把 17.63 GiB 权重整体读入统一内存，加上 KV 池与运行时开销，`MemAvailable` 低于约 85 GiB 时加载报 `RESOURCE_EXHAUSTED (code 8)`，`registration=failed`。同一台机器上若有其它占显存的推理服务在跑，需先确认可用内存再启动。加载失败后进程不会自行退出，需手动停掉再重试。

## 4. `--pool_backing=fixed` 首次可能误报资源不足

冷启动时偶发 `RESOURCE_EXHAUSTED`，重启一次通常自愈。内存紧张时改用 `--pool_backing=elastic`（默认值），代价是池增长时有一次重分配停顿。

## 5. xet 存储下载极慢

`Kujira/…-CHiPS-…` 仓库走 `cas-bridge.xethub.hf.co`，单连接实测约 0.3 MB/s，17.63 GB 需要十几小时。`scripts/dl-parallel.sh` 按字节区间切 16 段并发，总长度从 `content-length` 读取，下载后拼接并校验长度。

## 6. thinking 默认为开

`llm_config.json` 中 `thinking_default: true`。不关闭时，128 token 的预算会被推理过程吃满，`content` 返回空字符串，测速得到的是推理阶段的碎片速度。测试必须传 `chat_template_kwargs: {"enable_thinking": false}` 且 `max_tokens ≥ 256`。

## 7. RDNA2 及更早没有原生编译路径

Loom 官方 target guide：GCN / CDNA1 / RDNA1-2 无原生编译路径，只能走 SPIR-V/Vulkan（需 Vulkan 1.3 与 buffer device address）。原生支持 RDNA3（gfx1100-1103）、RDNA3.5（gfx1150-1153）、RDNA4（gfx1200-1201）。

RX 6700 XT（gfx1031，12 GB）不具备可用路径：Vulkan 路径下 kernel 仍是为 gfx1151 生成并调优的，跨架构无保证；显存也装不下 Q4_K_XL（17.63 GB），最低要到 IQ2_XXS（8.49 GB）。要跑需用 loom-skills 重新移植。

## 8. 多权重并存用独立模型目录，不要改原目录配置

直接改 `llm_config.json` 的 `gguf` 字段切权重，出问题后难回滚。做法是建独立目录，kernel 程序与草稿/视觉权重硬链接共享，只让 `llm_config.json` 与 `model.json` 指向不同主权重（`create-chips-model.sh`）。两套权重可分别启动，原目录保持不动。

## 9. 版本关系

- kernel 包内 `sources.local-2` 记录 `hrx-loom 0.3.0`（`hrx_system_sha e2c41a72`），但 `reproduce.sh` 与 `llm_config.json.sdk` 仍写 0.2.0。
- 0.2.0 与 0.3.0 都能加载同一 kernel 包，本机升级前后 decode 与 prefill 无差异（见 `benchmarks.md`）。
- 0.2.0 备份与回滚：`scripts/backup-before-upgrade.sh`，回滚为 `rm -rf .venv && cp -a .venv.bak-<TS> .venv`。

## 10. 引擎归属

Loom 是 AMD ROCm 的 tech preview 组件（`ROCm/hrx-system`，编译器内核源自 IREE fork），不是正式 ROCm 组件，接口与包格式都可能变。协议为 Apache-2.0 WITH LLVM-exception；模型包 Apache-2.0；loom-skills 为 MIT。
