# 分级神经元 M1：单神经元记忆、符号关系与多层散射（研究笔记）

## 定位

写给继续开发 [Issue #166](https://github.com/bfxh/trit/issues/166) 的维护者与编程智能体。本文基于主线
`0fe2901`（2026-11-27），说明 M0 已经有什么、Issue 追加 comments 还缺什么，以及为什么下一片应做成
“有界的单神经元证据 + 显式符号关系 + 确定性多层路由”，而不是先接 GPU 或重写整套记忆系统。

本文只做证据、边界、切片与验收设计，不代表功能已经落地；当前没有修改实现代码。

## 边界

- 主线是 #166 的 `trit-machines graded`；[Issue #167](https://github.com/bfxh/trit/issues/167)
  的 gpu-unlock / Ampere 研究保持独立，不作为 M1 的前置。
- 不做自然语言理解、外部模型、Python 训练或二进制现成件；符号映射是显式的 Rust 数据结构，不是模型推断。
- 不在 M1 重写三值记忆系统。先做可回放、可判红的追加式证据账本，语义稳定后再决定是否升级成独立记忆 crate。
- 不把 `trit-train`、`trit-wspace`、`trit-gpu` 直接加进 `trit-machines` 的运行时依赖；它们都是
  `publish = false` 实验层（`crates/trit-train/Cargo.toml:9`、
  `crates/trit-wspace/Cargo.toml:9`、`crates/trit-gpu/Cargo.toml:9`）。
- 不做实时 wall-clock 等待、多线程调度、多 GPU 或持久化文件格式。这些都需要先证明单线程、CPU、
  内存内账本满足不了需求。
- 本文不授权提交、推送、合并或发布。

## 正文

### 1. 主线锚点与变更规模

M0 来自 [PR #168](https://github.com/bfxh/trit/pull/168)，落点提交
`1e329d042f64360f2dfe75a459ff5827939ee4b0`。以 Issue 前的 `8cad77f47941ee30f6df485448772cc00db0dabc`
为基线，到当前 `0fe2901922204511d1744116e9fbb5235aa96dc5`：

```bash
git rev-list --count 8cad77f47941ee30f6df485448772cc00db0dabc..0fe2901922204511d1744116e9fbb5235aa96dc5
git diff --shortstat 8cad77f47941ee30f6df485448772cc00db0dabc..0fe2901922204511d1744116e9fbb5235aa96dc5
```

读数分别是 **489 commits**、**2,404 files changed / 470,130 insertions / 8,061 deletions**。
因此不能按 10 月的 Issue 文本直接补代码，必须先复用新底件并重新判边界。

`graded.rs` 自 M0 以来只有一次行为不变的 Clippy 改写（`b7b609e`，把索引循环改成迭代器）；
后续变化集中在资源上界、日志与测试，而不是分级语义本身。可由以下命令复核：

```bash
git log --oneline 1e329d042f64360f2dfe75a459ff5827939ee4b0..HEAD -- crates/trit-machines/src/graded.rs
git show b7b609e -- crates/trit-machines/src/graded.rs
```

### 2. M0 的当前状态

当前流水线在 `crates/trit-machines/src/graded.rs:175`：

```text
Find（逐块探针） → Wait（静默 tick） → Exchange（轮转发言） → Conclude（多数票 + quorum）
```

- `Find` 将神经元切成连续块并逐块驱动；`groups` 决定入选块数。评分公式见 `crates/trit-machines/src/graded.rs:226`，同分排序见 `crates/trit-machines/src/graded.rs:234`。这两处只描述静态块扫描，不涉及后续阶段。

- `Wait` 沿用冠军末态并静默推进 `wait_ticks`。实现见 `crates/trit-machines/src/graded.rs:194`。这里没有实时等待或外部时钟语义；该阶段只承担离散时间中的状态延续，不负责调度、路由或证据记录。

- `Exchange` 每组轮流发言，见 `crates/trit-machines/src/graded.rs:269`；状态续跑见 `crates/trit-machines/src/graded.rs:283`。全网络极性计入当前发言组，消息与证据显式化属于 M1。

- `Conclude` 的组间多数、组内平票、`Unknown` 清零与 `quorum` 收敛分别见 `crates/trit-machines/src/graded.rs:304`、`crates/trit-machines/src/graded.rs:354`、`crates/trit-machines/src/graded.rs:305`、`crates/trit-machines/src/graded.rs:318`。未知不会被补成确定结论。
- 强化只把 `0` 突触补成 `±1`，不翻转已有权重；同号兴奋、异号抑制
  （`crates/trit-machines/src/graded.rs:327`）。

按 [状态词规范](../positioning/STATUS.md#1-状态词只有四个不许用别的说法)，M0 目前只能记
**已实现未测**：有 6 个 graded 单测，但没有 graded 专属的 CLI 端到端断言。现有
`crates/trit-machines/tests/cli.rs:29` 覆盖 VM、CA、SNN 与未知子命令，
`crates/trit-machines/tests/limits.rs:51` 只覆盖 graded 的超大 `--size` 拒绝。

本次在当前主线实际复算：

```bash
cargo test -p trit-machines --locked
cargo run -q -p trit-machines --locked -- graded --size 64 --seed 7
```

测试读数：**35 passed / 0 failed**（24 unit + 4 CLI + 3 limits + 4 VM）。
CLI 金样：64 neurons、2 groups，命中块 `48..63`（score 83）与 `32..47`（score 78），
`grade=conclude`、`outcome=1`、3 rounds、stable_rounds=3，6/6 组票为 `1`。
这条读数用于后续“动力学不变”的回归锚点，不据此给出 M0 的端到端完成判定。

### 3. Issue #166 逐项缺口

| 需求 / comment | M0 现状 | M1 必须补的证据 |
|---|---|---|
| 自主搜寻，不手工指定目标 | 有；但只按连续块的外脉冲数 | 搜寻结果能落到单神经元记录与符号，而非只返回块号 |
| 找到后等待 | 有；只是固定 tick 静默 | 明确记录 Find→Wait 的边界与末态；暂不做实时等待 |
| 参与神经元双向交流 | 有；轮转发言 + 持久状态 | 每轮有显式 message / evidence，能回答谁说了什么、影响了谁 |
| 分布式多点交流 | 部分；`groups>2` 只是更多固定块 | 显式 layer 与 route，跨层 scatter 且顺序确定 |
| 收敛出结论 | 有；多数票 + 稳定轮数 | 结论带证据链、符号与关系，不只带一个三值字符 |
| 记录单个神经元，不记大状态块 | 没有 | 每条 `NeuronRecord` 只描述一个神经元的一次可解释事件 |
| 数字映射成文字 | 没有 | `text ↔ trits ↔ canonical bytes` 双向映射，非法编码拒绝 |
| 是否重做三值记忆系统 | Issue 明确未定 | M1 只做追加式小账本，不承诺完整记忆引擎 |
| scheduler 定位神经元并散布到多层 | 没有；块划分是静态连续区间 | `LayerMap` + 确定性 `ScatterPlan`，路由可回放 |
| 多层神经元互相交流 | 没有层拓扑 | 同一 `Network` 动力学不变，用层元数据组织跨层发言与证据 |

### 4. 当前必须先处理的风险

#### 4.1 #718：CLI 在预算校验前分配

`crates/trit-machines/src/main.rs:129` 先构造 `vec![drive; ticks]`，再调用
`snn::simulate_with_drive`；后者才在 `crates/trit-machines/src/snn.rs:274` 检查 `MAX_TICKS`。
因此超大 `--ticks` 会在拒绝前产生大分配。

修复已存在于 `ecdb816c0cf486f220b7a45e48e562b79ee0eba3`，包含
`crates/trit-machines/tests/ticks.rs` 的前置拒绝测试，但不在当前 `main`。M1 开工前应先确认该修复是否已经进入主线；
若仍未进入，单独做一个小 PR，不与记忆/路由混在一个 diff 里。

#### 4.2 单调用有上界，整条 graded 流水线没有总预算

`Network::random` 在分配平方矩阵前检查 `MAX_NEURONS`（`crates/trit-machines/src/snn.rs:127`），
单次 `run` 在分配 per-tick 数组前检查 `MAX_TICKS`。但 graded 会连续调用：

```text
seeds × probe_ticks + wait_ticks + rounds × groups × exchange_ticks
```

次 neuron-tick；每次 SNN tick 又遍历稠密 `size × size` 突触。现有
`GradeConfig::validate`（`crates/trit-machines/src/graded.rs:83`）没有合并预算，
所以“每次都没超”仍可能让整条流水线非常昂贵。M1 必须用 `checked_mul/add` 在模拟前计算并拒绝总预算，
且把读数写进 verdict。

#### 4.3 记录全部神经元 × 全部 tick 会复刻“大状态块”

Issue 明确反对记录大状态块。M1 只记录选定神经元的可解释事件（例如发放沿、发言沿、路由沿），
并对 records / symbols / relations 分别设上限；达到上限返回结构化 `Limit`，不静默截断。

### 5. 新主库设施如何复用

| 设施 | 当前能力与证据 | M1 取舍 |
|---|---|---|
| `trit-core::pack` | 5 trits/byte 的稳定线格式、canonical 解码与非法字节拒绝（`crates/trit-core/src/pack.rs:1`） | 直接复用做符号数字编码，不另造 pack |
| `trit-core::quant` | STE 三变体、逐行 scale、三值量化（`crates/trit-core/src/quant.rs:1`） | 只有真做参数学习时才用；M1 的 Hebbian 不冒充梯度训练 |
| `trit-schedule` | [稳定 API 清单](../../README.md)中的 L2 调度器；runtime/cancel/resumable/checkpoint（`crates/trit-schedule/src/resumable.rs:39`） | 合法上层依赖，但 M1 先保持单线程确定执行；出现长任务/抢占需求再接入 |
| `trit-capacity` | 显存观测 + 三值准入（`crates/trit-capacity/src/lib.rs:130`）；探针当前只取第一张卡（`:251`） | CPU M1 不需要；未来 GPU 准入可复用，不能把它当多卡调度器 |
| `trit-log` | 当前 machines 已用统一诊断日志（`crates/trit-machines/src/main.rs`） | 继续走日志；结果与证据仍留 stdout / verdict |
| `trit-train` / `trit-wspace` / `trit-gpu` | 实验层、`publish=false` | 不作 `trit-machines` 运行时依赖；需要共享时先下沉到可发布底件 |

#### 5.1 相邻实现：可参照，不可冒充 #166

| 现有设施 | 当前语义与证据 | 与分级神经元的边界 |
|---|---|---|
| `trit-learn::TernaryDense` | 批量三值 QAT、前向/反向与外部优化器分工（`crates/trit-learn/src/dense.rs:1`） | 是可发布的 L3 训练原语，可叠层；不是脉冲神经元 scheduler，也不记录单神经元事件。P4 真做梯度学习时再评估 |
| `trit-attn::TernaryMemory` | 整数矩阵上的三值键值编码/解码（`crates/trit-attn/src/memory.rs:28`） | `publish=false` 实验层，不作 M1 运行时依赖；可作未来记忆语义参照，不等于可回放的神经元证据账本 |
| `trit-graph::TriMpnn` | 三态转移表、入边消息与多轮传播（`crates/trit-graph/src/mpnn.rs:94`） | 同属 `publish=false` 实验层；是一层图消息传递，没有层拓扑、神经元定位或跨层散射协议 |
| `trit-gpu::run_chain` | 有依赖的若干层在同一设备、同一 submit 内链式执行（`crates/trit-gpu/src/matmul_wf32_plan/chain.rs:72`） | 是单卡前向链，不是神经元通信或多卡调度；M1 不引入 |
| `scripts/depth_sweep.py` | 进程级 GPU 租约、并发槽与确定性选卡（`scripts/depth_sweep.py:73`） | 是实验进程编排，不是进程内神经/SNN scheduler；不能据此宣称已有神经网络多卡交换 |

[Issue #167](https://github.com/bfxh/trit/issues/167) 的“没有 GPU 后端”旧前提已经过期：当前主线有 GPU
计算路径。仍未解决的是 cooperative-matrix / tensor-core GEMM，以及独立的神经多卡调度语义；现有
`run_chain` 只证明单设备层链，`depth_sweep.py` 只证明进程级选卡。这两件事继续与 #166 的 M1 分开。

### 6. 建议的目标语义（M1）

目标不是“更像大脑”，而是让现有四档回路产生**可定位、可解释、可回放**的证据：

```text
当前：block score → stateful turns → ternary verdict
目标：block score → NeuronRecord[] → Symbol/Relation[] → LayerRoute[] → verdict + evidence ids
```

#### 6.1 最小数据模型

| 类型 | 最小字段 | 不变量 |
|---|---|---|
| `NeuronRef` | `layer: u16`、`index: u16` | layer 连续覆盖全部神经元，index 唯一 |
| `Symbol` | `text: String`、`digits: Vec<Ternary>` | digits 非空且受限；canonical bytes 唯一；重复编码拒绝 |
| `NeuronRecord` | `id/seq`、`tick`、`grade`、`round`、`speaker`、`neuron`、`symbol`、`membrane`、`polarity`、`fired` | 一条记录只含一个神经元；id 单调；未知显式为 `Unknown` |
| `Relation` | `from`、`to`、`kind`、`polarity` | 端点存在；方向明确；只记实际观察，不补猜测 |
| `RouteHop` | `round`、`speaker`、`listener_layer`、`symbol`、`evidence` | 路由顺序确定；证据 id 存在；跨层目的地在 `LayerMap` 内 |
| `BudgetReading` | `neuron_ticks`、`synapse_visits`、`records`、`limit_hits` | 全部用饱和/checked 算术；超限在分配前拒绝 |

建议的初始上界是 `MAX_SYMBOLS=1024`、`MAX_SYMBOL_TRITS=64`、`MAX_RECORDS=4096`、
`MAX_RELATIONS=8192`。这些是**设计假设**，不是性能读数；实现 PR 必须用真实 trace 开销复核后再定默认值。

#### 6.2 符号语义

- `text` 是显式 token 标签，不做 NLP；`digits` 是三值序列。
- 编码走 `trit_core::pack::pack`，严格读回走 `unpack_canonical`；非法 byte、非 canonical padding、
  长度不符都返回错误（`crates/trit-core/src/pack.rs:31`、`:121`）。
- 同一 digits 只能绑定一个 text；同一 text 也不能对应多套 digits。冲突返回结构化错误，不“最后一个赢”。
- M1 只验证 round-trip 与查找确定性，不声称符号具有语言学或模型语义。

#### 6.3 关系语义

首批只保留可观察关系：`CoActive`、`Precedes`、`Drives`、`Inhibits`。
每条关系必须指向至少一条 `NeuronRecord`；没有证据就写 `Unknown` 或不写，不能用多数票补成事实。
M1 不引入 STDP、信用分配或梯度学习；现有 zero-only Hebbian 继续作为独立、可关闭的动力学选项。

#### 6.4 多层与散射

- `LayerMap` 只给现有稠密 `Network` 的神经元索引加层元数据，不复制第二套动力学。
- `Find` 仍可先按块打分；命中后把块映射到一个或多个 layer。
- `Exchange` 的 speaker 与 listener 都带 `NeuronRef`；`groups>2` 不再只是“更多块”，而是显式跨层路由。
- 同一 seed/config/memory 输入必须产生逐字节相同的 route 顺序与 JSON；先单线程，不用哈希表遍历顺序。
- 消息先作为证据与关系进入账本，不立即改变膜电位；若未来要让消息调制动力学，必须另立语义与回归用例。

### 7. 切片与验收门

#### P0 · 基线硬化（独立小 PR）

- 确认或重放 #718 的前置 ticks 校验；若 `ecdb816` 已在主线则不重复实现。
- 给 graded 增加第一条 CLI 端到端断言：固定 `--size 64 --seed 7`，钉住 assemblies、3 轮、`+1` 收敛。
- 加 graded 总预算：模拟前计算 neuron-ticks 与 synapse visits，溢出/超限返回 `NetworkError::Limit`。
- 门：当前金样动力学逐字段不变；超大 ticks 在分配前拒绝；预算变异必须被测试杀死。

#### P1 · 单神经元 trace（仍是 #166 主 PR 的第一片）

- 在 `graded` 下新增 records/trace 子模块；不要继续把 548 行的 `graded.rs` 堆到 800 行以上
  （单文件上限见 `AGENTS.md:14`）。
- 记录 Find 命中、Wait 末态、每次 Exchange 发言的选定神经元事件；输出 `BudgetReading`。
- `Verdict` 与 CLI JSON 只做加法字段；不开启 trace 时旧金样保持不变。
- 门：每条 record 只含一个神经元；同 seed 两次运行 JSON 完全相同；record 上限触发结构化错误；
  trace 关闭/开启时动力学字段完全一致。

#### P2 · 符号与关系账本

- 新增 symbols/relations 子模块，复用 `trit-core::pack`。
- CLI 增加显式符号输入（建议 JSON 文件或 `--symbol`，不在 M1 做自然语言解析）。
- 门：text→digits→pack→canonical unpack 100% round-trip；非法 byte/padding/重复绑定全部拒绝；
  relation 端点存在；反向 relation 变异必须判红。

#### P3 · 多层调度与散射

- 新增 layers/routes 子模块，提供 `LayerMap` 与确定性 `ScatterPlan`。
- 用一个 3 层、至少 3 groups 的金样覆盖跨层发言；另一组负例保证不存在的 layer/route 被拒绝。
- 门：层覆盖完整且无重叠；路由逐轮确定；每个 listener 只按计划到达；交换 layer 顺序必须改变结果，
  不能出现“层元数据只是装饰”的存活变异。

#### P4 · 持久化与学习（只有 P1–P3 的验收门通过后才决定）

- 若证据账本需要跨 run 使用，先定义版本化格式与回放语义，再讨论是否抽独立 crate 或下沉通用底件。
- 若要改已有权重，先用 oracle 区分 Hebbian、STDP、STE/QAT；不把 zero-only 填充说成训练完成。
- 若仍需长任务暂停/恢复，再评估 `trit-schedule` 的 `ResumableTask` 与 checkpoint，而不是提前引入。

### 8. 明确不做的选项

| 选项 | 不做的原因 | 重新评估条件 |
|---|---|---|
| 立刻重写三值记忆系统 | Issue 自己尚未定语义；会把调度问题与存储格式问题耦合 | P1–P3 的账本语义稳定，并出现跨 run 刚需 |
| `trit-machines → trit-wspace/trit-train/trit-gpu` 运行时依赖 | 违反实验层发布边界；WSP/训练/GPU 的生命周期与语义都更重 | 通用能力下沉到可发布 crate，且有独立调用方 |
| M1 接 GPU / 多 GPU | 当前 SNN 是稠密整数 tick 动力学，GPU 加速需要先解决稀疏事件与确定性归约 | CPU profile 证明 SNN 是瓶颈，且后端对拍通过 |
| M1 做实时或多线程 scheduler | 会先引入不确定顺序与抢占语义，掩盖记忆/路由问题 | 单线程 trace 证明 wall-clock 或吞吐不足 |
| 用符号做自然语言问答 | 超出 Issue 的“数字就是文字”映射范围 | 有明确语料、oracle 与端到端验收 |
| gpu-unlock 作为 #166 前置 | 解锁只影响 FP16/BF16 tensor-core FMA；当前内核仍无 cooperative-matrix 路径 | #167 先做出可实测的 tensor-core GEMM |

### 9. 验证清单

实现切片至少过以下本地门；文档阶段先过文档三项：

```bash
python scripts/doc_pointers.py
python scripts/claims_evidence.py
python scripts/docs_hygiene.py

cargo test -p trit-machines --locked
cargo clippy -p trit-machines --all-targets -- -D warnings
cargo fmt --all --check
python scripts/module_budget.py
python scripts/mutation_check.py --pkg trit-machines
python scripts/layers.py
RUSTDOCFLAGS="-D warnings" cargo doc -p trit-machines --no-deps
```

新增变异至少覆盖：预算不检查、记录跨神经元、符号非 canonical 解码、relation 方向反转、
layer 路由恒等、quorum 判断反转。每条都必须有对应测试点名杀死，不能只跑绿。

## 未证栏

- M1 范围尚未经维护者确认；本文是建议，不是已批准需求。
- 64-neuron CLI 金样与 35 条测试只在当前 `0fe2901` 主线复算；未在干净 worktree、CI 或其他平台复跑。
- `MAX_SYMBOLS/MAX_SYMBOL_TRITS/MAX_RECORDS/MAX_RELATIONS` 的默认值没有 trace 内存与耗时读数；
  补证需要 P1 在多规模档记录峰值内存、序列化字节数和 wall-clock。
- 跨层散射没有真实 benchmark；补证需要 3 层以上、不同 groups/rounds 的路由确定性与端到端断言。
- `trit-schedule` 接入 graded 的编译成本、抢占行为和 checkpoint 体积未测；M1 默认不接。
- #718 修复提交 `ecdb816` 存在，但未合入当前主线；补证是合入后重跑 ticks 集成测试。
- 当前 crates 内没有搜到 `CooperativeMatrix` / `OpCooperativeMatrix` / `cuBLAS` 等符号，
  这只能说明主线没有显式张量核路径，不能替代硬件或 SASS 级审计；#167 仍需独立验证。
