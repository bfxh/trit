# GPU / 模型工程工具链对照图：Python 生态 → 本仓权威产物

> **定位**：给智能体和开发者用的「先查再做」总入口。每次想新建 kernel、训练器、数据加载器、格式转换器、profiler 或 Python 等价工具前，先按本文的关键词和代表名搜一遍，确认本仓有没有、有多深、权威产物在哪。

> **用法（智能体第 0 步）**：先搜本文的 Python 代表名或中文能力名 → 命中「厚/中」就直接读「权威产物」并复用；命中「浅/缺」再读 §2–§4 的优先级和突破想法，不要从零另起炉灶。

> **快照**：2026-12-28，基于 `origin/main`（含 PR #1831）。状态来自源码、测试与门禁的实际存在，不替代逐项跑机；新改动若改变下表路径或能力面，请同步更新本文件。

## 0. 一分钟结论

- **已经很厚**：三值 WGSL 内核、单 block 常驻推理图、原生 Vulkan 常驻命令缓冲、WF32 设备状态自动调优、GPU 侧 QAT/Adam/反向、`trit-parts` 端到端训练与断点、safetensors/GGUF/WSP/TTX/TPM 权重格式、内容指纹与独立复核、变异与文档/危险代码门。
- **有但浅**：反向计算按模型手写、训练循环随模型各写一份、数据读取绑定图像/点云专用格式、GPU 性能剖面主要靠墙钟计时与临时 probe、配置/实验追踪停留在 JSON 清单、模型导出和计算图编译只服务当前 block。
- **真正关键缺口**：① GPU 内建时间线/分阶段 trace 与稳定 probe 工具；② 通用静态反向传播/小张量图；③ 文本 tokenizer + 通用流式 DataLoader；④ 训练断点（优化器状态/RNG/步数）的通用格式；⑤ Triton 式 kernel 代码生成/配置搜索与编译缓存；⑥ 面向真实生成的 serving（KV cache、批处理、生成采样）。

## 1. Python 能力 → 本仓产物总表

图例：**厚** = 有源码、测试/读数与明确入口；**中** = 有可用实现但边界明显；**浅** = 探针/组件/专用脚本；**缺** = 仓内没有该通用层；**政策不做** = `AGENTS.md` 明确禁掉的 Python 生产路径。

### 1.1 环境、构建与依赖

| Python 常见能力（代表） | 本仓状态 | 权威产物（先查这里） | 深度 / 关键缺口 |
|---|---|---|---|
| 环境隔离与包管理（pip / uv / conda / venv / poetry） | 厚（Rust 工作区）；政策不做（Python 包） | `Cargo.toml`、`Cargo.lock`、`rust-toolchain.toml`、`scripts/dev.py` | 58 个 crate 用一个工作区和锁文件；Python 脚本只用于测试门禁与对齐基线（`AGENTS.md`），没有 venv/pip 项目。 |
| 原生扩展与 wheel 构建（PyO3 / maturin / cibuildwheel / CMake） | 政策不做 | 无 `pyproject.toml`；产物是 Rust crate/二进制与 `trit-wasm` 的 wasm | 外部 Python 调用只能走 CLI 或文件桥；若以后要零拷贝，先设计稳定 C ABI，不回到 Python 运行时。 |
| 依赖策略、供应链与发布门（pip-tools / lock / SBOM / trusted publishing） | 厚 | `deny.toml`、`scripts/publish_graph.py`、`scripts/release_verify.py`、`scripts/ci_integrity.py`、`.github/workflows/release.yml` | 有可发布 crate 边界、依赖拒绝规则、发布校验与 CI 完整性门；代价是 185 个 Python 脚本的维护与发现成本偏高。 |
| GPU 运行时与驱动栈（CUDA / cuDNN / NCCL / Triton） | 厚但单栈（Vulkan） | `crates/trit-gpu`（wgpu 30 + WGSL）、`crates/trit-gpu-raw`（ash 0.38 + naga 30 → SPIR-V）、`crates/trit-gpu/examples/multiqueue_vk.rs` | 没有 CUDA/PTX/ROCm 路径；对比基准在 `benchmarks/cuda-oxide-compare`、`benchmarks/cutile-compare`、`benchmarks/gpulib-vulkan-compare`。 |
| 容器与可复现设备环境（NVIDIA Container / devcontainer / conda-pack） | 浅 | `containers/device-env/README.md`、`crates/trit-gpu/examples/device_env_check.rs`、`crates/trit-gpu/examples/device_calibrate.rs` | 只有本地最小 rootfs 容器说明与设备探测/校准示例，没有官方 Docker 镜像、CUDA 镜像或一键环境矩阵。 |

### 1.2 张量、计算图与自动微分

| Python 常见能力（代表） | 本仓状态 | 权威产物（先查这里） | 深度 / 关键缺口 |
|---|---|---|---|
| 张量、dtype、广播、视图与 stride（NumPy / torch.Tensor） | 缺（通用层） | `crates/trit-core`、`crates/trit-ops`、`crates/trit-parts/src/npy.rs` | 有位切片 `TriVec`/`TriBit` 和手写切片；没有通用 N 维 strided Tensor/广播视图；`trit-tensor` 是双线性算法验证器，不是张量运行时。 |
| 反向自动微分与函数变换（torch.autograd / torch.func / JAX grad / vmap / jit） | 浅（按模型手写） | `crates/trit-learn/src/dense.rs`、`crates/trit-train/src/layer.rs`、`crates/trit-gpu/src/attn_core.rs`、`crates/trit-parts/src/backward.rs`、`crates/trit-parts/src/bin/parts_gradcheck.rs` | 每个网络/内核手写 backward 并对拍 CPU f64；没有通用 tape、动态图、vmap 或高阶梯度。 |
| 神经网络层与模型库（torch.nn / transformers / timm / diffusers） | 中（专用） | `crates/trit-gpu/src/block`、`crates/trit-attn`、`crates/trit-parts/src/tconv/net.rs`、`crates/trit-parts/src/depthnet.rs`、`crates/trit-graph/src/mpnn.rs` | 有 transformer block、三值注意力块、部件卷积网络、深度/纹理/场景模型与 TriMPNN；没有 token embedding/LLM 模型库。 |
| 计算图捕获、融合与导出（torch.compile / torch.export / ONNX / TVM / XLA） | 浅 | `crates/trit-gpu/src/resident`、`crates/trit-ir`、`crates/trit-build`、`crates/trit-graph` | resident 图只为当前 block 手写融合（QKV、O+LN2、W3 split/reduce、DirectAttn）；`trit-ir` 偏表达式 DAG；没有通用张量 IR 的融合/布局 pass，也没有 ONNX 导出。 |
| Kernel DSL、JIT 与自动调优（Triton / CuPy RawKernel / torch.compile） | 浅（关键瓶颈） | `crates/trit-gpu/src/matmul_wf32_plan/state.rs`、`crates/trit-gpu/src/wf32_tune_state.rs`、`crates/trit-gpu-raw/src/infer.rs`、`crates/trit-gpu/examples/mask2_lab.rs` | 手写 WGSL + naga 校验/SPIR-V 与状态感知 `TuneCache`；没有运行时 DSL/代码生成、通用 schedule 搜索或编译缓存，改内核通常要整体重编译（本轮实验仍靠临时 probe 二进制）。 |

### 1.3 GPU 内核、常驻运行时与显存

| Python 常见能力（代表） | 本仓状态 | 权威产物（先查这里） | 深度 / 关键缺口 |
|---|---|---|---|
| 三值矩阵乘与位并行点积（BitNet / popcount kernel） | 厚（本仓强项） | `crates/trit-gpu/README.md`、`crates/trit-gpu/src/matmul_wf32.rs`、`crates/trit-gpu/examples/mask2_lab.rs`、`benchmarks/cuda-oxide-compare` | 三值 3-popc、mask2、split-K 等有实测和负结果；深度绑定当前形状族与 RTX 4060 Ti 口径，不是任意 shape 的自动最优。 |
| F32 GEMM、通用算子、注意力与归一化（cuBLAS / FlashAttention / ATen） | 中 | `crates/trit-gpu/src/matmul_f32_gemm.rs`、`crates/trit-gpu/src/attn_fused.rs`、`crates/trit-gpu/src/resident_attn.wgsl`、`crates/trit-gpu/src/ln.rs`、`crates/trit-gpu/src/dp4a_gpu.rs`、`crates/trit-parts/src/gpu.rs` | 热点算子较厚（f32 GEMM、融合注意力、DirectAttn、LN/LN-proj、dp4a、conv/pool/convt）；没有通用 reduction/broadcast/softmax API。 |
| 常驻推理与图重放（CUDA Graph / TensorRT engine / llama.cpp graph） | 厚（单 block） | `crates/trit-gpu/src/resident.rs`、`crates/trit-gpu-raw/src/infer.rs`、`crates/trit-gpu/tests/resident_raw.rs`、`crates/trit-gpu/tests/resident_fused.rs` | 原生 Vulkan 常驻命令缓冲、单次提交多 kernel、输出缓冲复用；只覆盖 resident block，换模型/形状要另写 plan 与 shader。 |
| 显存分配、复用与地址别名（PyTorch caching allocator / CUDA unified memory） | 中 | `crates/trit-gpu/src/gpu_arena.rs`、`crates/trit-capacity/src/lib.rs`、`crates/trit-gpu/src/matmul_wf32_plan/resident.rs` | 有生命周期图别名 arena、固定绑定复用与显存三值准入；没有通用动态缓存分配器或异步回收。 |
| 多队列与异步传输（CUDA streams / events） | 浅（探针） | `crates/trit-gpu/examples/multiqueue_vk.rs` | 有原生 Vulkan 多队列 + timeline semaphore 真机探针与校验；常驻推理链路仍为单队列，未接生产调度器。 |
| 训练内核（AdamW / QAT / 卷积反向 / attention backward） | 中（单 block/部件） | `crates/trit-gpu/src/adam.rs`、`crates/trit-gpu/src/adam_dev.rs`、`crates/trit-gpu/src/train_block`、`crates/trit-gpu/src/qat_quant.rs`、`crates/trit-parts/src/gpu_bwd.rs`、`crates/trit-gpu/tests/block_train.rs` | GPU 侧梯度归约、融合 Adam、QAT 量化、卷积反向都有对拍；只服务当前模型，没有通用优化器状态、混合精度或梯度检查点。 |
| 性能剖面、时间线与显存快照（torch.profiler / Nsight / ncu / TensorBoard） | 浅（关键缺口） | `crates/trit-gpu/src/bench.rs`、`crates/trit-gpu/examples/device_calibrate.rs`、`crates/trit-gpu/examples/wf32_bench.rs` | 只有墙钟计时与校准示例；没有 Vulkan/wgpu timestamp query、pass 级时间线、显存快照或 occupancy 指标，新优化实验常需临时 probe 测试。 |
| 纹理、采样与渲染（torchvision / kornia / graphics） | 中（专用） | `crates/trit-gpu/src/texture.rs`、`crates/trit-gpu/src/sampler.rs`、`crates/trit-gpu/src/render.rs`、`crates/trit-texture` | TT3/TTX 三值纹理解码、采样、渲染预览；不是通用图像/视觉库，GPU rasterizer 也偏专用。 |

### 1.4 数据、训练、量化与权重格式

| Python 常见能力（代表） | 本仓状态 | 权威产物（先查这里） | 深度 / 关键缺口 |
|---|---|---|---|
| Dataset、DataLoader、流式读取与 shuffle（PyTorch DataLoader / HF datasets / WebDataset / DALI） | 浅 | `crates/trit-data`、`crates/trit-parts/src/data.rs`、`crates/trit-splat/src/ply.rs`、`crates/trit-mmap` | `trit-data` 偏语料质检/去污/混合/清单；`trit-parts` 读 PNG/NPY；`trit-splat` 读 PLY/相机；无通用 batch/sampler/worker 预取。 |
| Tokenizer 与文本预处理（HF tokenizers / sentencepiece） | 缺（文本模型关键） | `crates/trit-wspace/examples/export_sts_embeddings.py`、`crates/trit-wspace/examples/export_bias_activations.py`、`scripts/train_query_layer.py`、`scripts/train_ffn.py` | 仓内没有 Rust tokenizer 或文本数据集；现有 BERT/STS 的句向量与部分训练基线仍由 Python 离线导出，只作对齐输入。 |
| 训练循环、QAT/STE、优化器与损失（torch.optim / Lightning / HF Trainer） | 中（专用）+ 浅（通用） | `crates/trit-learn`、`crates/trit-train`、`crates/trit-gpu/src/train_block`、`crates/trit-parts/src/bin/parts_train` | `trit-parts` 有单模型完整循环（Adam/SGD、LR 衰减、梯度累加、断点续跑、评估、宽度扩张）；不通用：换模型要重写循环，无统一 Trainer、混合精度或参数组配置。 |
| 量化、PTQ、GPTQ 与低比特（bitsandbytes / GPTQ / AWQ / BitNet / llama.cpp） | 厚（三值与低比特） | `crates/trit-learn/src/quant.rs`、`crates/trit-wspace/src/gptq.rs`、`crates/trit-wspace/src/residual.rs`、`crates/trit-gpu/src/qat_quant.rs`、`docs/results/LESSONS.md` | 三值 STE、GPTQ、残差侧车、QAT 有实测与负结果；无通用 int4/int8 推理栈，量化格式与 WSP 绑定。 |
| 模型与权重 I/O、checkpoint（torch.save / safetensors / HF Hub / ONNX / GGUF） | 厚（权重格式）+ 缺（训练状态） | `crates/trit-wspace/src/safetensors.rs`、`crates/trit-wspace/src/wsp2.rs`、`crates/trit-wspace/src/wsp3.rs`、`crates/trit-wspace/src/wsp4.rs`、`crates/trit-export/src/lib.rs`、`crates/trit-texture/src/ttx.rs` | WSP1/2/3/4、WSPM、safetensors（F32/F16/BF16、2D）、GGUF v3 自定义 `TYPE_TRIT=100`、TTX、TPM 各有读写；没有通用训练断点（优化器状态/RNG/步数打包），GGUF 不与上游 llama.cpp 互通。 |
| 评估、指标、实验追踪与配置（lm-eval / torchmetrics / wandb / TensorBoard / Hydra） | 浅（有审计无平台） | `crates/trit-learn/src/metrics.rs`、`crates/trit-wspace/src/eval.rs`、`crates/trit-wspace/src/oracle.rs`、`crates/trit-learn/src/manifest.rs`、`crates/trit-bench` | 有内容指纹、独立复核器、oracle/证书、交错计时与变异门；没有统一 run 存储、曲线看板、超参配置层。 |
| 测试、属性测试、模糊、变异与性能门（pytest / Hypothesis / pytest-benchmark / mutmut） | 厚（门禁文化） | `crates/trit-gpu/tests`、`crates/trit-fuzz`、`scripts/mutation_check.py`、`scripts/claims_evidence.py`、`scripts/module_budget.py`、`scripts/doc_pointers.py` | 41 个 GPU 集成测试文件、187 个变异清单、能力句/行号/翻译/预算/危险代码门；问题在入口分散，新 agent 不易一次找全。 |

### 1.5 服务、分布式、互操作与部署

| Python 常见能力（代表） | 本仓状态 | 权威产物（先查这里） | 深度 / 关键缺口 |
|---|---|---|---|
| 推理服务、连续批处理、KV cache 与生成采样（vLLM / TensorRT-LLM / TGI / ONNX Runtime） | 缺 | `crates/trit-gpu/src/resident.rs`、`crates/trit-wspace/src/mcp.rs`、`crates/trit-wspace/src/cli/cli_mcp/http/respond.rs` | 只有单 block 常驻前向与权重编辑 MCP 控制面；无 tokenizer、KV cache、批调度、生成采样或 HTTP 生成服务；`sampler` 是纹理采样而非 LLM sampler。 |
| 多卡与分布式训练/推理（torch.distributed / NCCL / FSDP / DeepSpeed / Ray） | 缺（仅设计稿） | `docs/plans/MULTI-CHIP.md`、`crates/trit-gpu/examples/multiqueue_vk.rs` | 单进程单 GPU 路径；多队列只在单设备内做真机探针；多芯片文档是设计稿并显式排除大模型/多机范围。 |
| 多后端可移植（CPU/CUDA/ROCm/Metal/NPU） | 中（CPU + Vulkan） | `crates/trit-ops`、`crates/trit-dot`、`crates/trit-gpu`、`crates/trit-parts/src/backend_wgpu.rs`、`crates/trit-gpu/examples/device_calibrate.rs` | CPU 三值内核 + wgpu/Vulkan GPU；NPU 为 `crates/trit-gpu/examples/device_adapt/npu_sim.rs` 行为仿真；Metal/DX12/ROCm/NPU 真机验收缺位。 |
| 零拷贝互操作（ctypes / PyO3 / DLPack / `__array_interface__` / C ABI） | 缺（Python 生产层政策不做） | `crates/trit-wspace/src/safetensors.rs`、`crates/trit-export/src/lib.rs`、`crates/trit-parts/src/npy.rs` | 只有文件桥；没有 C ABI/cdylib/DLPack 视图或共享内存协议；`AGENTS.md` 要求 Python 只做测试对齐，不新增生产 Python 路径。 |
| 打包、部署与服务编排（pip / wheel / Docker / systemd / K8s） | 中（Rust 二进制） | `crates/trit-cli`、`crates/trit-gpu`、`crates/trit-wspace`、`crates/trit-parts/src/bin`、`.github/workflows/release.yml` | 有 CLI/多二进制与 release 工作流；无 pip 包、官方 Docker 镜像、服务编排或托管部署。 |

### 1.6 可观测性、文档与 Agent 发现

| Python 常见能力（代表） | 本仓状态 | 权威产物（先查这里） | 深度 / 关键缺口 |
|---|---|---|---|
| 日志、诊断与调试（logging / rich / pdb / faulthandler） | 中 | `crates/trit-log`、`crates/trit-doctor`、`crates/trit-bench` | 有结构化日志、医生快照、JSON 审计与统计计时；GPU 侧错误定位仍依赖测试和人工排查。 |
| 文档、API 检索与索引（Sphinx / MkDocs / docstring / llms.txt） | 中（门禁强、入口散） | `docs/README.md`、`docs/reference/ATLAS.md`、`scripts/doc_pointers.py`、`scripts/docs_translation_gate.py`、`scripts/claims_evidence.py` | 184 篇 docs 有行号对账、翻译完整、能力句与链接门；缺按能力反查的总入口（本文补齐）；`README.md` 重复的搜索关键词与一句话块已删。 |
| Agent 能力发现与防重复造轮（无直接 Python 等价） | 浅（本文起步） | `AGENTS.md`、`crates/trit-doctor`、`docs/reference/GPU-MODEL-TOOLCHAIN-MAP.md` | 有纪律、台账与医生命令，但没有机器可读能力 registry 和“新建前先查”硬门，导致智能体反复提议补已有工具链。 |

## 2. 成熟度收敛：哪些能直接用，哪些是关键不成熟

- **可直接复用（不要再造）**：三值/位并行 CPU 内核（`crates/trit-ops`、`crates/trit-dot`、`crates/trit-simd`）；三值 WGSL 内核与常驻单 block 推理（`crates/trit-gpu`、`crates/trit-gpu-raw`）；WF32 计划调优缓存（`crates/trit-gpu/src/matmul_wf32_plan`）；QAT/GPTQ/残差侧车（`crates/trit-learn`、`crates/trit-wspace`）；`trit-parts` 端到端训练与断点（`crates/trit-parts/src/bin/parts_train`）；权重格式与指纹（`crates/trit-wspace`、`crates/trit-export`、`crates/trit-learn/src/manifest.rs`）；证据门禁（`scripts/*`）。
- **关键不成熟 #1（P0）GPU 内核可观测性与实验台**：当前只有墙钟计时（`crates/trit-gpu/src/bench.rs`）和临时 probe（本轮网格/裁剪实验反复重建 binary），没有一次跑出 QKV/W3/W1/DirectAttn 各段耗时的常驻命令缓冲 trace；这让每轮优化定位成本高、A/B 噪声大。
- **关键不成熟 #2（P0）通用反向传播**：`crates/trit-learn/src/dense.rs`、`crates/trit-train/src/layer.rs`、`crates/trit-gpu/src/attn_core.rs`、`crates/trit-parts/src/backward.rs` 各自手写 backward；加一个新层/新损失就要重写梯度并由人保证对拍，这是模型迭代速度的第一瓶颈。
- **关键不成熟 #3（P0 文本 / P1 视觉）数据与 tokenizer**：`crates/trit-data` 是语料质检而非训练 DataLoader；文本特征与基线仍靠 Python 脚本离线导出（`scripts/train_query_layer.py`、`crates/trit-wspace/examples/export_sts_embeddings.py`）；没有 torch 式 Dataset/sampler/prefetch 与 tokenizer。
- **关键不成熟 #4（P1）通用训练循环与 checkpoint**：`trit-parts` 的循环很强但是单模型定制；没有共享 Trainer、参数组/LR 调度、混合精度、通用 checkpoint（优化器状态/RNG/全局步数）格式。
- **关键不成熟 #5（P1）Kernel DSL/代码生成与编译缓存**：`crates/trit-gpu/src/wf32_tune_state.rs` 只有固定候选的运行时调优；新增 kernel 变体靠手写 WGSL 与重编译，没有 Triton 式参数化代码生成、配置空间与 pipeline 二进制缓存。
- **关键不成熟 #6（P2）产品级 serving**：常驻前向只覆盖单 block，缺 tokenizer、KV cache、分页显存、连续批处理与生成采样；在进入真实 LLM/生成产品前必须先补，否则只能当内核库和实验底座。

## 3. 值得从 Python 借的设计，以及不要抄的屎山

| 借鉴对象 | 借什么 | 落到本仓什么产物 |
|---|---|---|
| `safetensors` | 极简 header + offset、只读单张量 seek、不读整文件、用 JSON 元数据保持可读 | 扩展现有 `crates/trit-wspace/src/safetensors.rs` 到 F16/BF16 以外的元数据/分组描述，保持与 Python 工具可互读。 |
| `torch.testing.assert_close` / `torch.autograd.gradcheck` | 统一容差、统一报告、随机种子与数值反例最小化 | 做一个统一 `trit-parity` 或门禁入口，收编 `parts-gradcheck` 与各 kernel 对拍；当前散落在 `crates/trit-gpu/tests` 与各 crate 测试。 |
| `torch.profiler` / Nsight Systems | pass 级时间线、显存曲线、kernel 表、可对比 trace | 用 Vulkan/wgpu timestamp query 做 `trit-gpu` 常驻链路 trace，输出 JSON 并接 `trit-bench` 做回归门。 |
| `Triton` 的 `@autotune` | 参数化 kernel 配置空间、候选实测、按设备+形状缓存 | 扩展现有 `Wf32Plan::autotune_with_state` 与 `TuneCache` 到 tile/工作组/布局参数，并加 WGSL 代码生成。 |
| `torch.utils.data.DataLoader` / `Hydra` | 确定性 sampler、预取、可复现配置与断点游标 | 把 `crates/trit-mmap`、`crates/trit-learn/src/manifest.rs`、`crates/trit-data` 合成确定性的 shard reader（带游标/RNG），不复制 Python 运行时。 |
| `vLLM` / `TensorRT-LLM` | 分页 KV cache、连续批处理、prefill/decode 分离 | 只在进入 LLM 生成线时做最小 `trit-serve`：复用 `crates/trit-gpu/src/resident.rs` 与 `crates/trit-gpu-raw/src/infer.rs` 的持久命令缓冲。 |

### 3.1 逐项：为什么不抄

| 不抄项 | 为什么不抄（代价 / 风险 / 约束） | 本仓用什么替代 | 例外 / 可借边界 |
|---|---|---|---|
| Python 运行时 / GIL / import 副作用（CPython 嵌入） | 嵌入解释器会把启动时 import、全局状态与 GIL 带进常驻推理；多线程预取与 GPU 提交互相掣肘，报错还要跨 Rust/Python 两套栈定位 | Rust 单进程二进制直接调用 `crates/trit-*`；需要对照时只跑离线脚本 | `scripts/*.py` 只做门禁与 Python 基线离线导出，不进生产路径（`AGENTS.md`） |
| `pip` / `conda` / `venv` 依赖汤 | 无锁传递依赖、wheel ABI 与 Python 小版本强绑定，复现靠环境碰运气；传递依赖的供应链审计难做 | `Cargo.toml` + `Cargo.lock` + `deny.toml` + `scripts/publish_graph.py`；发布边界可机械检查 | 跨语言对比放进独立 benchmark 目录，不并入主构建 |
| `pickle` / `torch.save` 任意对象反序列化 | 反序列化可执行任意代码，格式无 schema，跨版本即坏；checkpoint 里藏类路径与优化器对象，无法逐字段审计 | 纯数据格式 WSP/safetensors/TTX + `crates/trit-learn/src/manifest.rs` 内容指纹；解析器拒绝未知 tag 与越界长度 | 只借 `safetensors` 的 header+offset、只读 seek 与 JSON 元数据，不借 pickle 对象图 |
| eager 动态图与运行时 autograd tape | 每个小算子都走 Python dispatch，显存与生命周期不可预知，常驻命令缓冲与多队列难以重放；出错时难定位到具体内核 | 静态 plan、手写融合图与显式 CPU f64 对拍（`crates/trit-gpu/src/resident.rs`、`crates/trit-parts/src/bin/parts_gradcheck.rs`） | 借 `torch.autograd.gradcheck` / `torch.testing.assert_close` 的容差与随机反例方法；以后做极简静态 tape `trit-grad`（§4 第 3 条） |
| CUDA / PTX / cuDNN / NCCL 绑定 | 单厂商锁死、驱动与闭源库安装矩阵重，Windows/Linux/移动端不可移植；多卡集合通信本仓当前用不到 | wgpu 30 + WGSL 与 `crates/trit-gpu-raw` 的 ash/naga→SPIR-V 原生 Vulkan 常驻缓冲；跨平台有明确回退 | 与 CUDA 的对照只取 `benchmarks/cuda-oxide-compare` 的读数，不做运行依赖 |
| Triton / `torch.compile` 式运行时 JIT | 首次运行触发大编译，缓存与 Python/驱动版本绑定，错误延迟到运行期；离线与 CI 复现成本高 | 编译期 WGSL + naga 校验 + `Wf32Plan::autotune_with_state` / `TuneCache` 按设备与形状选候选 | 借 `@autotune` 的参数空间与按设备+形状缓存思想；以后做 Rust 侧参数化 WGSL 生成与离线编译缓存（§4 第 6 条），不引入 Python JIT |
| DataLoader 多进程 worker 生态 | multiprocessing 的 fork/pickle、worker 崩溃传播与随机种子传递坑多；在 Rust 里照搬一套 worker 调度不划算 | `crates/trit-mmap` + `crates/trit-data` + 内容指纹 shard；确定性游标与 RNG 随 checkpoint 保存 | 借确定性 sampler、预取与断点游标语义，不借 Python worker 模型 |
| Hugging Face Hub / `transformers` / wandb 托管运行时 | 在线仓库、账号令牌、遥测与远程模型代码执行，离线或内网不可复现；升级会静默改变行为 | 本地权重格式（WSP/GGUF/TTX）+ 本地 manifest/证书 + 离线 CLI | 只借接口文件（如 `tokenizer.json`）与 checkpoint 命名习惯，不依赖其托管服务 |
| Python 生产零拷贝桥（ctypes / PyO3 / cffi / DLPack） | 把生命周期、ABI、异常映射风险引入热路径，还要长期维护 Python 包；本仓政策是 Python 只做测试对齐 | 文件桥（safetensors/TTX/NPY）与 CLI 退出码；外部消费先走文件协议 | 零拷贝只在 Rust 内部缓冲；外部 C 消费者确有需要才做稳定 C ABI（§5 P2-2） |
| Notebook / 复制粘贴训练循环 / 无 schema 的 JSON 配置 | 隐藏执行顺序与本地路径，靠手工改脚本续跑；实验配置不可校验、不可判红、不可对比 | 可重复运行的 Rust 二进制 + `trit-parts` 训练模板 + 测试与门禁；配置走结构体与版本化文件格式 | 借 Hydra 的可组合配置与覆盖思想，不复制 YAML 魔术和 notebook 隐式状态 |

## 4. 突破性想法（不是补作业，是借本仓结构做 Python 做不好的事）

1. **能力图谱即代码 + Agent 预检门（P0，立刻可做）**：把本文表格落成机器可读 `capabilities` JSON（字段：`id`、`python_alias`、`status`、`paths`、`command`、`gap`、`layer`），给 `trit-doctor` 增加 `--capabilities` 关键词查询；`AGENTS.md` 规定任何新建 crate/benchmark/kernel 前先查命中，CI 检查新建模块必须引用已有 id 或新增条目。好处：把「我们已经有了」变成可机械拦住的规则，直击反复造轮子。验收：`trit-doctor --capabilities gradcheck` 返回唯一权威入口；重复新建同类 benchmark 的 PR 被门禁判红。
2. **常驻命令缓冲时间线（P0，最痛）**：给 `trit-gpu-raw` 与 wgpu 路径加 `vkCmdWriteTimestamp` / `QuerySet` 分阶段时间戳（qkv、w1、w3_split、w3_reduce、direct_attn、ln、epilogue、host_sync、readback），用同一个常驻 binary 输出 JSON trace；`trit-bench` 做交错 A/B 与回归阈值。验收：无需临时 probe 测试即可复现本轮约 0.35 ms 级 block 的分段耗时（误差 ±1 µs 内），且 CI 有一份基线 trace 可对账。
3. **极简可验证静态反传（`trit-grad`，P0）**：只做当前模型需要的 10–15 个算子（matmul、add/mul、SiLU、LN/RMSNorm、softmax attention、三值 STE、CE/MSE），前向建静态 tape，反向用同一 IR 生成 WGSL/CPU 参考；每个算子强制随机种子 gradcheck 与有限差分对拍。相比 PyTorch 不追动态图与高阶微分，换取零 Python 开销、可证明的梯度覆盖与常驻命令缓冲融合。验收：用 Rust 训练一个 2 层 block，梯度与 CPU f64 参考误差在 1e-4 量级，无需手写 backward。
4. **原生数据 shard + tokenizer（P1）**：实现最小 BPE/unigram tokenizer（读 `tokenizer.json` 即可，不依赖 HF 运行时）和确定性 shard reader（内容指纹来自 `crates/trit-learn/src/manifest.rs`，游标/RNG/断点进 checkpoint）；把 `scripts/train_query_layer.py`、`crates/trit-wspace/examples/export_sts_embeddings.py` 从「生产必需」降为「仅独立对照」。验收：同一份数据在两个线程数下采样序列逐 token 一致，断点续训无重复样本。
5. **统一核验门 `trit-check`（P0–P1）**：把现有 `scripts/claims_evidence.py`、`scripts/doc_pointers.py`、`scripts/docs_translation_gate.py`、`crates/trit-fuzz`、`scripts/mutation_check.py`、`crates/trit-bench` 的统计能力收成一个可读报告入口；每个 kernel 的 parity/property/benchmark 结果写同一 JSON 标准，CI 只认该报告。Python 生态的 pytest 生态赢在「一条命令、插件多」；我们用「一条命令、每行带复算证据」超越。
6. **Kernel 代码生成与编译缓存（P1，Triton 的轻量答案）**：给 WGSL 加 Rust 参数化代码生成（tile 尺寸、工作组大小、br/bc、split-K 作为编译期常量），naga 校验后缓存 `(shader_hash, device, pipeline_layout) → SPIR-V/pipeline`，并与 `TuneCache` 连接做离线候选搜索；这样当前那种「改一行 WGSL 重编译整个 crate、还要写临时 probe」的循环可缩到单二进制内参数扫描。验收：同一 binary 启动后扫描 ≥8 个配置，选优结果与手工 A/B 在 1% 内一致并写回缓存。
7. **面向生成的常驻 KV 增量（P2，条件触发）**：只有当模型线进入 LLM/自回归生成时才做：在 `trit-gpu-raw` 常驻命令缓冲里放 KV cache 缓冲区与按位置的增量 step，配合分页显存与采样；复用 `trit-gpu` 的 QKV/DirectAttn 内核。先保证与 Python 参考逐 token 对齐，再谈吞吐；不做通用 serving 框架。

## 5. 一起打的名单（按优先级排）

- [ ] P0-1 能力 registry JSON + `trit-doctor --capabilities` + `AGENTS.md` 新建前预检门（基础是本文件表格）
- [ ] P0-2 `trit-gpu` timestamp trace / 固定 probe 命令，消灭临时测试二进制
- [ ] P0-3 统一 `trit-check` 报告（parity / gradcheck / property / bench 门槛）
- [ ] P1-1 `trit-grad` 极简静态反向传播
- [ ] P1-2 原生 `trit-tokenizer` + 确定性 shard DataLoader
- [ ] P1-3 通用训练 checkpoint（优化器状态/RNG/步数）与 `trit-parts` 模板抽象
- [ ] P1-4 WGSL 参数化代码生成 + 编译/调优缓存
- [ ] P2-1 最小常驻 KV cache / 生成 step（进入 LLM 线时触发）
- [ ] P2-2 稳定 C ABI / 零拷贝视图（仅当外部 Python/C 消费者需要；不新增 Python 生产层）
- [ ] P2-3 多队列生产调度与多后端真机验收

## 未证栏

- 本文是能力地图，不是逐项跑机报告：除门禁脚本外，未在本次逐项重跑所有 crate 测试；状态词按仓内源码、测试文件与文档证据归类，精确读数以各 crate 的 README、测试和报告为准。
- Python 代表库按 2026 年常见工具列举（PyTorch / JAX / Triton / safetensors / HF / vLLM 等），不评价其版本差异与许可；只借设计思想，不引入依赖。
- `docs/README.md` 索引、`scripts/doc_pointers.py`、`scripts/claims_evidence.py`、`scripts/docs_translation_gate.py` 的结果见提交说明；若路径或能力变化，更新本文件并重跑这些门。