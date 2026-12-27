# trit —— Rust 三值推理底座（三值逻辑 · 三值权重 · 平衡三进制实验层）

[![CI](https://github.com/bfxh/trit/actions/workflows/ci.yml/badge.svg)](https://github.com/bfxh/trit/actions/workflows/ci.yml)
[![crates.io](https://img.shields.io/crates/v/sansheng.svg)](https://crates.io/crates/sansheng)
[![docs.rs](https://docs.rs/sansheng/badge.svg)](https://docs.rs/sansheng)

**是什么**：可嵌入、可判红的三值**推理底座**——三值逻辑在这里实现一次，生产链项目按 git pin 取用。
在二进制机器上，把 `{-1,0,+1}` 真正能落地的那一层做成可复用 Rust crate：三值逻辑（Kleene K3 /
Łukasiewicz Ł3 / Bochvar B3）、真值表与穷举等价、双导轨打包、CPU 掩码与 tryte 查表内核、
GPU 三值内核、位平面 ALU、三值权重训练（STE/QAT）、TT3/TTX 资产容器、`.tri` 语言服务器、
WASM Playground 与 `trit` CLI。

**不是什么**：不做 EDA 全流程，不做通用模型检验器，不做硬件四态 `0/1/X/Z` 仿真；
稳定 API 面**没有**平衡三进制整数类型——平衡三进制只作为**实验层**的编码（`trit-codec::balanced`）
与浮点表示（`trit-float`）存在。定位正本 [docs/positioning/DESIGN.md](docs/positioning/DESIGN.md)，
三层用词表 [docs/specs/TERMINOLOGY.md](docs/specs/TERMINOLOGY.md)。

**搜索关键词**：Rust ternary · balanced ternary · trit · three-valued logic · Kleene K3 ·
Łukasiewicz · Bochvar · BitNet · ternary weights · ternary GPU kernel · 5 trits per byte ·
GF(3) · ternary codec · ternary inference · QAT · STE · 三进制 · 三值逻辑。

> 一句话：不是"把 float 换成三值"，而是把 `{-1,0,+1}` 能**省带宽**、能**去掉乘法**、
> 能**表达"未知"**这三件事，分别做成有实测、可复算的 crate。

**搜索关键词**：Rust ternary · balanced ternary · trit · three-valued logic · Kleene K3 ·
Łukasiewicz · Bochvar · BitNet · ternary weights · ternary GPU kernel · 5 trits per byte ·
GF(3) · ternary codec · ternary inference · QAT · STE · 三进制 · 三值逻辑。

> 一句话：不是"把 float 换成三值"，而是把 `{-1,0,+1}` 能**省带宽**、能**去掉乘法**、
> 能**表达"未知"**这三件事，分别做成有实测、可复算的 crate。

## 一眼看强弱（同机实测，复算入口在每张图下面）

![CPU 流式吞吐](docs/assets/speedup.svg)

![每参数存储](docs/assets/bits.svg)

![GPU 矩阵乘](docs/assets/gpu.svg)

- **CPU 流式**：tryte 查表 **124.4 GMAC/s = 15.2× f32、2.0× Q4_0**，每参数只要 0.2 B。
- **自动选核** **129.8 GMAC/s（15.8× f32）**，有效带宽 32.5 GB/s，已贴近本机 33 GB/s 的访存墙。
- **GPU**：三值 3-popc **0.104 ps/MAC，2.9× f32 最优内核**（RTX 4060 Ti，512×4096×512）。
- **精度**：三值权重是精确的 `±1/0`，流式 `max_err` 3e-5；Q4_0 是 1.2e-1。
- **不是只省字节**：掩码内核把 `x·{-1,0,+1}` 变成按位加减，全程无浮点乘法。

### 和谁比、不跟谁比

| 对标 | 同机实测 | 结论 |
|---|---|---|
| f32 / f16 / Q4_0 | 是 | 上面三张图；Q4_0 是 0.5 B/参数，tryte 是 0.2 B |
| llama.cpp | 否 | 不做同机对比，也不引用外部读数 |
| BitNet b1.58 | 否 | 都是 ~1.6 bit/参数；没有同机模型读数，不宣称快慢 |

## 三进制的代价（先看再决定用不用）

- **浮点精度更差**：同比特存储，三值浮点误差上界是二进制的 **3 倍**（白丢约 1.58 bit）。
- **GPU subgroup 路径更慢**：1.341 vs SIMT 0.298 ps/MAC（**4.5×**）。
- **2-popcount 是负结果**：比 3-popcount 慢 1.9%。
- **tryte 只在大行数赢**：49152 行仍比掩码慢 5.5%，反超点在 65536 行。
- **CPU 三值内核没打满带宽墙**：掩码 21.5、tryte 24.9 GB/s vs 33 GB/s（65–75%）。
- **STE 变体在小任务上同分**：选型需要更大/带噪任务。
- **打包算术不划算**：三进制进位串行，本仓只做逻辑 + 位并行点积。

完整清单与复算命令：[docs/results/LESSONS.md](docs/results/LESSONS.md)（经验与负结果）。

定位与边界：[docs/positioning/DESIGN.md](docs/positioning/DESIGN.md)。

本库**收什么、不收什么**（含数据与二进制政策、跨仓分工）：[docs/positioning/SCOPE.md](docs/positioning/SCOPE.md)。

每条能力到底是什么状态（已跑通 / 已实现未测 / 组件 / 已否证）：[docs/positioning/STATUS.md](docs/positioning/STATUS.md)。

新代码归位（算子 / 算法 / 学习 / 生产链）判据与门：[docs/positioning/LAYERS.md](docs/positioning/LAYERS.md)、`python scripts/layers.py`。

该搬进 / 该新开 / 该搬出与排序：[docs/positioning/ROADMAP.md](docs/positioning/ROADMAP.md)。

网安/逆向技术调研（PYAS、KSword 与静态二进制分析的对照、证据等级与路线图）：
[docs/security/SECURITY-RE.md](docs/security/SECURITY-RE.md)。

网络安全面 M0（pcap → 双向流 → 三值弃权判决，含授权边界与未校准声明）：
[docs/security/SECURITY-NET.md](docs/security/SECURITY-NET.md)。

ARM64 真实样本校准（语料哈希、修复前后读数、独立复算）：[docs/reference/N1-ARM64-CALIBRATION.md](docs/reference/N1-ARM64-CALIBRATION.md)。

## 预编译产物

GitHub Releases（`v0.3.1` 起）提供：

| 平台 | 产物 |
|---|---|
| Linux x86_64 | `trit-linux-x86_64.tar.gz` |
| Windows x86_64 | `trit-windows-x86_64.zip` |
| macOS arm64 | `trit-macos-aarch64.tar.gz` |
| 校验 | `SHA256SUMS` |

压缩包与 `SHA256SUMS` 都由 GitHub Actions OIDC 生成 SLSA provenance（`actions/attest-build-provenance`），可用 GitHub CLI 验证来源：

```bash
gh attestation verify trit-linux-x86_64.tar.gz --repo bfxh/trit
gh attestation verify SHA256SUMS --repo bfxh/trit
```

## 工作区

| crate | 内容 |
|---|---|
稳定 API（对外承诺的子集，**25 个**，均可发布到 crates.io）：

| crate | 内容 |
|---|---|
| `sansheng` | 三生：统一入口伞包（re-export 稳定 API） |
| `trit-bdd` | BDD（canonical）等价判定、三值量化、精确模型计数（`count_models_bdd`） |
| `trit-belnap` | Belnap 四值（T/F/B/N）的 opt-in 语义 |
| `trit-bench` | 基准测量底件：确定性三值生成、交错轮次、计时段内重复、min/median/max 与单位换算 |
| `trit-capacity` | 容量观测与准入判决：执行前回答「会不会把显存/RAM 打爆」 |
| `trit-circuit` | 组合网表 X 传播、stuck-at/桥接可测性、ATPG、STA-lite、技术映射、结构化 Verilog |
| `trit-clean` | 三值约束检查 + 精确修复计数（数据清洗 M0） |
| `trit-cli` | `trit` 命令行 |
| `trit-core` | `Ternary`、`TriState`（0/1/Z）、三值拓扑、K3/Ł3/B3、AST、解析器、位并行 `TriBit`、位切片 `TriVec` |
| `trit-count` | 三值表达式精确模型计数：dual-rail CNF + DPLL + 组件缓存；约束计数（`--constraint`）；策略文件计数（`--policy`）；DPLL / 穷举 / BDD 三方对拍；`--fuzz-cnf` 直喂随机子句集 |
| `trit-eval` | 求值、真值表、穷举等价、化简 |
| `trit-export` | 三值权重 GGUF 容器：GGUF v3 最小子集 + `trit-codec` 5 trits/byte |
| `trit-fuzz` | 测试语料底件：确定性三值向量 / 表达式 / CNF 子句集（只喂测试与 fuzz，不进产品路径） |
| `trit-immune` | 免疫系统核心：`{-1,0,+1}` 裁决 + DeltaDB 式因果 DAG（K3） |
| `trit-ir` | 三值表达式的 DAG IR、pass 框架、`.tspec` 前端与 IR 证书（CSE + 双求解器 + 有界全枚举；C/Lean 产物往返复核；`trit ir cert` / `trit ir check` 离线复核） |
| `trit-learn` | 三值训练原语与神经组件：量化、STE 三变体、scale 梯度；批量 QAT 全连接层、损失/激活/优化器（实验层共用） |
| `trit-mdd` | 多值决策图（多进制打包）+ GF(3)[x] / GF(2^k)[x] 多模数残数：三值等价判定与算术/编码恒等式，产出可复算证书 |
| `trit-mmap` | 只读文件映射：Unix `mmap` / Windows `CreateFileMapping` |
| `trit-mv` | 有限 MV-代数（Łukasiewicz 链）与 t-norm 族 |
| `trit-num` | 数值原语：补偿求和、Welford、最小二乘/岭回归、中位数与缺失插补 |
| `trit-policy` | 三值决策表的构建期验证 |
| `trit-sat` | dual-rail + SAT 等价判定与反例 |
| `trit-schedule` | 三值依赖的静态 DAG 调度（True/False/Unknown） |
| `trit-simd` | 位运算 SIMD 抽象：popcount / XOR-popcount 运行时派发（AVX512 / POPCNT / NEON / 标量） |
| `trit-wasm` | WASM 绑定：给 `playground/` 的求值、真值表、等价 |

**实验层**（`publish = false`，不属于稳定 API；彼此**不许互相依赖**，否则 `cargo package` 会断）。
共 **21 个**，判定以清单为准：`grep -l "publish = false" crates/*/Cargo.toml | wc -l`：

| crate | 内容 | 入口 |
|---|---|---|
| `trit-net` | 三值权重前向 + `X` 输入「确定/弃权」+ `TRN1` 模型格式 + STE 反向传播 | `trit-net infer/train/format` |
| `trit-machines` | 三值栈式解释器 / 一维元胞自动机 / `{-1,0,+1}` 突触脉冲神经元 / 分级回路（自主搜寻→等待→双向或散布交流→收敛） | `trit-machines vm\|ca\|snn\|graded` |
| `trit-codec` | 5 trits/byte、平衡三进制、GF(3) `[4,2,3]` 纠错、按分布选编码、零拷贝视图 | `trit-codec pack\|plan\|...` |
| `trit-float` | 平衡三进制浮点：舍入模式、同比特范围/精度交换、Takum 式锥形精度原型（同比特精度仍是二进制的 3 倍误差） | `trit-float stats\|range\|rounding` |
| `trit-attn` | 注意力 = 快权重 FFN 的双视角、三值整数关联记忆、可训练三值注意力块（注意力+残差+FFN，QAT + 全链 STE） | `trit-attn demo\|train` |
| `trit-build` | 三进制构建工具（M0–M3）：`.tri` / Verilog 子集 → 化简 + e-graph 饱和重写 → TRB2 / CSV / C / 双导轨 / WGSL；默认 lean，`--full` 出派生面 | `trit-build <src> [--out DIR]` |
| `trit-dot` | 位并行三值/二值点积（XNOR+POPC 的适用边界）、块级稀疏、硬件 `popcnt` 运行时派发 | `trit-dot bench` |
| `trit-gpu` | WGSL `countOneBits` 内核（`--features gpu` 构建） | `trit-gpu bench --trits N` |
| `trit-graph` | 三态结构基础：稠密/CSR 三态图、超图、树分解容器、议会、1-WL、图核、PageRank、TriMPNN、端到端三态分类 | 库（无二进制） |
| `trit-ops` | 三值推理算子（双导轨掩码 / tryte 查表 / 自动选核）：流式 15.8× f32、0.2 B/参数 | `bench`（`crates/trit-ops`） |
| `trit-parts` | 部件平面头（k 位三进制 + valid）的 GPU 实现：训练、验证与深度/提取族读数 | `parts-verify` / `parts-depth-verify` |
| `trit-texture` | TT3/TTX 三值纹理容器：8×8 块 2.125 bpp、GF(3) CRC-16、CPU/GPU 解码；TTX3 万级档案（瓦片化/层级混搭/流式解码，10240² 基面） | `trit-texture` |
| `trit-unsafe` | 用 K3 审 unsafe：Safe / Unknown / Risky 按 crate 合成；17 类高危形态 + extern 声明块 | `trit-unsafe` |
| `trit-redteam` | 产物红队：硬化/泄密/双导轨/fuzz/侧信道 + 前端/后端产物识别（wasm/html = 前端，PE/ELF = 后端） | `trit-redteam` |
| `trit-procscan` | 进程行为扫描 + 网络面检查（地址分类/外联/监听面/扇出/SYN_SENT/前后端角色） + 动态追溯/追踪（ppid 链回溯 + 后代子树 + 证据绑定） + MCP 配置优化（非管理员可用的证据面） | `trit-procscan` |
| `trit-gamescan` | 游戏环境扫描 Phase 0：Ternary 三值判定、结构/物理 oracle、sphere/capsule/box 穿模、受控污染、checkpoint 回滚与恢复混沌测试 | 库（无引擎/MCP 依赖） |
| `trit-re` | PE/ELF 逆向台账：节熵 / 导入能力面 / 叠加段 / PDB 与编译器指纹 / build-id；导入函数交叉引用（x86/x86-64/ARM64 的 IAT 与 ELF PLT/GOT，三值）、函数边界（`.pdata` / 符号表 / `.eh_frame` / `.debug_frame`）、函数级归属与同函数能力共现 → 三值判定 + 四值冲突，JSONL 输出 | `trit-re triage <PATH> [--jsonl] [--xref] [--functions]` |
| `trit-train` | 三值训练 M0：STE 三变体 + 每行 scale + 位平面 ALU | `train-bench` |
| `trit-lsp` | `.tri` 语言服务器：诊断 / 悬停真值表 / 补全 / 文档符号 / 定义-引用-高亮-重命名 / 矛盾律-排中律-语义分歧深层诊断 | `trit-lsp` |
| `trit-wspace` | 三值权重空间编程：可 diff 的 WSP1 权重 IR、事务式补丁与逐位回滚、原子序列/条件分支脚本、无梯度最小修补（小网络完备 BFS、大网络束搜索）、单点/两编辑/三组合提议（实测失配变化排序）、单样本解释、行级消融探针（大网读取，pilot 消融校准选行）、行内 trit 定位（按位置活跃度选点）、三值任务向量（多任务投票合并）、候选直用、哈希链审计日志（权重链 + 行为链，验链 + 重放，分片 header + oracle 表，流式校验/重放，检查点续放）、隐藏单元置换对齐合并、三值任务向量投票合并（可选消隐藏置换）；CLI + MCP 二十二工具（运行时 schema 校验、artifact_ref/oracle_ref 复用、统一验证块、schema 缓存、延迟/错误/输出指标、stdio 并发） | `trit-wspace read/verify/task-merge/script/patch/repair/propose/explain/probe/localize/audit/shard/audit-shards/replay` / `trit-wspace mcp` |
| `pwaudit` | 离线口令审计 M0：零依赖 md5/MD4/SHA-1/SHA-256/SHA-512/NTLM、三值判定与可复算台账（不落明文）、四档排序（word/class/rank/score） | `pwaudit --targets <清单> --dict <词表> --out <台账> --i-own-this "<授权声明>"` |

### 拆出去的仓

| 仓 | 内容 | 拆法 |
|---|---|---|
| [`bfxh/trit-vcs`](https://github.com/bfxh/trit-vcs) | 内容寻址的协作版本库：BLAKE3 + CDC 分块 + 哈希链审计 + 写前认领门 + MCP 工具面 | `git subtree split` 带 12 笔历史迁出；`trit-core`/`trit-orch` 按 `rev` pin 回本仓，**不复制**（正本仍在这里） |

本仓不再保留 `crates/trit-vcs`，也不保留它的变异登记表与夜间 Git 镜像脚本（已随 trit-vcs 退场）。

## 其他语言参考实现（非默认）

`other-languages/` 存放跨语言**参考实现**，只用于借鉴语义与边界；**不进入 Cargo 工作区、不被 Rust crate 依赖、不参与默认发布、不作为本仓默认实现**。

<!-- OTHER-LANGUAGES:START -->
| 语言 | 路径 | 定位 | stable 覆盖 | 缺口 |
|---|---|---|---|---|
| Lean 4 | `interop/lean/` | 形式语义锚点（无 Mathlib） | 738/738 | 无 |
| asm | `other-languages/asm/` | 三进制热内核验证（scalar/intrinsics/asm） | 699/738 | `pack5` 缺 15 条：错误向量由标量/主仓覆盖，asm 快路径跳过；`belnap4_bitplane`(8)、`k3_bitplane`(7) 未承诺：不提供 interop 位平面编解码入口；`kgate`(9) 未承诺：准入表不在汇编热点范围 |
| asm-arm64 | `other-languages/asm-arm64/` | GF(3) NEON 内核基准 | —（内核基准） | 仅内核基准，不承诺 interop profile |
| C | `other-languages/c/` | core 参考切片（header-only） | 694/738 | `belnap4`(36)、`belnap4_bitplane`(8) 未承诺：opt-in Belnap4 不在 C core 切片范围 |
| Go | `other-languages/go/` | K3/KGate/pack5 参考实现 | 687/738 | `belnap4`(36)、`belnap4_bitplane`(8) 未承诺：README 明确不实现 Belnap4；`k3_bitplane`(7) 未承诺：未提供 K3 位平面编解码 API |
<!-- OTHER-LANGUAGES:END -->

表由各实现的 `port.json` 生成（`python3 scripts/other_languages_gate.py --write`）；缺口按 golden vectors 逐条对账。

新增语言前先读 [other-languages/README.md](other-languages/README.md)：只有存在明确消费方或生态桥接时才加，避免把维护面摊大。

跨语言互操作规范与 golden vectors 见 [interop/](interop/README.md)。

## 文档翻译

文档以中文为源语言；完整的英文镜像（以及未来其他语言）放在 `i18n/<lang>/`，逐块对照源文、摘要锁定并拒绝半翻译。契约与流程见 [i18n/README.md](i18n/README.md)，门禁为 `python3 scripts/docs_translation_gate.py`。

## 三态与三值拓扑

`TriState` 表示 0 / 1 / Z（高阻），与逻辑未知 `X` 区分：`Z` 不驱动总线，可被其他驱动覆盖。
`TriState::resolve` 逐条解析驱动，0 与 1 同时驱动报冲突；`TriStateBus` 做逐位解析，
`to_ternary()` 把 `Z` 映射为 `Unknown`。

`TernaryTopology` 是有向图的三值可达性：边值 `True` / `Unknown` / `False`；路径值取边值最小值，
同一对节点取所有路径最大值。纯 `True` 路径 → `True`，只有含 `Unknown` 边的路径 → `Unknown`，
没有可用路径 → `False`；`False` 边视为断开。

```rust
let mut graph = TernaryTopology::new(3);
graph.add_edge(0, 1, Ternary::Unknown)?;
graph.add_edge(1, 2, Ternary::True)?;
assert_eq!(graph.reachability(0)?, vec![
    Ternary::True, Ternary::Unknown, Ternary::Unknown,
]);
```

## 三值调度（`trit schedule`）

静态 DAG 调度：依赖边可以是 `True`（必需）、`False`（可选，忽略）或 `Unknown`（未知）。
`Unknown` 不会被猜成可运行，而是把任务及依赖它的任务标记为 `deferred`，给出原因。

```json
{
  "workers": 2,
  "tasks": [
    {"id": "a", "duration": 3},
    {"id": "b", "duration": 2, "deps": [{"task": "a"}]},
    {"id": "c", "duration": 1, "deps": [{"task": "a", "required": "Unknown"}]}
  ]
}
```

```bash
trit schedule tasks.json --workers 2 --format json
```

输出 `scheduled`（开始/完成/worker/优先级）、`makespan`、`critical_path` 和 `deferred`
（`unknown_dependency` / `blocked_by`）。这是**静态调度**：不负责实际执行、抢占、取消或故障恢复。

### Runtime（库）

`trit_schedule::run_runtime(tasks, workers, CancelToken)` 按依赖完成动态取任务：

```rust
use trit_schedule::{CancelToken, RuntimeTask, run_runtime};
let tasks = vec![RuntimeTask::new("a", vec![], |token| {
    if token.is_cancelled() { return Err("cancelled".into()); }
    // ... 实际工作 ...
    Ok(())
})];
let report = run_runtime(tasks, 2, CancelToken::new()).unwrap();
```

取消是**协作式**的：未开始的任务不再启动；已经在跑的任务不会被强杀，必须自己检查 token。
失败或取消后停止派发新任务，报告 `completed` / `failed` / `cancelled` / `deferred`。

资源配额用 `RuntimeConfig::with_capacity(Resources::new(cpu, memory))`，任务用
`RuntimeTask::with_requirements(...)` 声明需求；队首任务放不下时等待，不跳过它去塞低优先任务。
运行中的任务**不会**被抢占；优先级只影响准入顺序。

### 可恢复任务协议（resumable）

需要真正抢占时，任务要实现 `ResumableTask::step`：每次只推进一个有界步骤，返回
`Progress::Yield` 表示可在步骤边界暂停；对象本身保存检查点状态。

```rust
use trit_schedule::{Progress, ResumableSpec, RuntimeConfig, StepContext, run_resumable,
                     CancelToken, ResumableTask};

struct Job { done: usize }
impl ResumableTask for Job {
    fn step(&mut self, _ctx: &StepContext) -> Progress {
        self.done += 1;
        if self.done == 10 { Progress::Done } else { Progress::Yield }
    }
}
let report = run_resumable(
    vec![ResumableSpec::new("job", vec![], Job { done: 0 })],
    RuntimeConfig::new(1),
    CancelToken::new(),
).unwrap();
```

`run_resumable` 是**单线程步进式参考执行器**；`run_resumable_threaded` 是多线程版本：
worker 在 `Yield` 边界检查更高优先级任务，必要时把当前任务放回 ready 并释放资源，
任务对象保留、之后从原状态继续。两者都不强杀正在执行的 `step`。

两个 runtime 报告都包含 `RuntimeMetrics`：`started/completed/failed/cancelled/deferred/
preemptions/steps/peak_usage`。`started` 按任务去重，抢占后恢复不会重复计数。
### 检查点协议（checkpoint）

任务实现 `CheckpointTask::save_state` 编码自身状态；恢复方实现 `TaskRestorer::restore`
按任务 id 重建任务。`Checkpoint` 带格式版本，`CheckpointStore` 按 id 覆盖保存。
`CheckpointedTask` 把检查点任务包成普通 `ResumableTask`，在每次 `Yield`/`Done` 后写入
共享存储，单线程/多线程执行器都能直接用。

```rust
let store = Arc::new(Mutex::new(CheckpointStore::new()));
let task = CheckpointedTask::new("counter", Counter::new(10), Arc::clone(&store));
let report = run_resumable(
    vec![ResumableSpec::new("counter", vec![], task)],
    RuntimeConfig::new(1),
    CancelToken::new(),
).unwrap();
// 进程重启后：
let restored = store.lock().unwrap().restore(&MyRestorer, "counter")?;
```

状态编码格式由任务决定（JSON / bincode / 自定义字节），协议只规定边界与版本。

落盘用 `FileCheckpointStore`：布局 `<root>/v1/<hex(task_id)>/<generation>.json`。
每次保存写同目录临时文件，再 `rename` 到**新**代文件，不覆盖旧代；加载取最大代。
`prune(task_id, keep)` 控制保留代数，`remove(task_id)` 清理任务目录。

`index()` 扫描版本目录生成按 task id 排序的 `CheckpointIndex`（task id、最新代、状态字节数），
只读元数据不加载状态；`task_ids()` / `index_json()` 便于外部工具消费。

多进程写同一根目录时用 `try_lock()` / `lock_timeout()` / `lock()` 获取跨进程锁；
锁是 `v1/.lock` 目录的原子创建，`CheckpointLock` 丢弃时自动释放。锁不自动加在
`save`/`load` 上，调用方需在临界区显式持有。

重启用 `restore_specs`：按静态描述 `ResumableSpecDef` 从 `CheckpointSource`（内存或文件）
读取检查点，存在则 `TaskRestorer` 恢复，不存在则 `TaskFactory` 建新任务，再交给 runtime。

```rust
let specs = restore_specs(defs, &file_store, &MyRestorer, &MyFactory)?;
let report = run_resumable_threaded(specs, config, CancelToken::new())?;
```

指标可直接导出 Prometheus/OpenMetrics 文本：

```rust
let text = report.metrics.to_prometheus();          // 前缀 trit_schedule
let text = report.metrics.to_prometheus_with("ci"); // 自定义前缀
let text = report.metrics_prometheus();             // 报告便捷方法
```

## 三生（sansheng）

crates.io 包名用拼音 `sansheng`（`三生` 不能直接作 crate 名）。伞包统一暴露核心 API：

```toml
[dependencies]
sansheng = "0.12"
```

```rust
use sansheng::{equivalent_symbolic, Algebra, Parser};
```

CLI 仍是 `trit`（`cargo install trit-cli` 或下载 Release 二进制）。

API 文档：<https://docs.rs/sansheng>。

## 快速开始

```bash
cargo run --release -p trit-cli -- eval "a & b" -s "a=1,b=X"
cargo run --release -p trit-cli -- equiv "a & (b | c)" "(a & b) | (a & c)"
cargo run --release -p trit-cli -- -a lukasiewicz equiv "X => X" "1"
cargo run --release -p trit-cli -- equiv --symbolic "..." "..."   # 大变量数走 SAT
cargo run --release -p trit-cli -- equiv --symbolic --binary-all --stats "..." "..."
cargo run --release -p trit-cli -- equiv --symbolic --minimize "a & (b | !b)" "0"
cargo run --release -p trit-cli -- equiv --bdd "a & (b | c)" "(a & b) | (a & c)"
cargo run --release -p trit-cli -- quantify "a | !a" --vars a --kind forall
cargo run --release -p trit-cli -- verify examples/policy.json
cargo run --release -p trit-cli -- ir cert "(a & b) | (a & c) | (b & c)" -o maj3.cert  # 节点表 + 27 位真值串
cargo run --release -p trit-cli -- ir check maj3.cert                              # 重建 DAG、重算并逐位比对
cargo run --release -p trit-cli -- ir check a.cert b.cert                          # 多份：逐份 OK/FAIL，末尾汇总
cargo run --release -p trit-cli -- ir check --manifest certs.list                   # 按清单：每行一份路径，相对清单目录
cargo run --release -p trit-cli -- ir cert "a & b" | cargo run --release -p trit-cli -- ir check -  # `-` 读标准输入
cargo run --release -p trit-cli -- prove "(x+1)^2" "x^2+2*x+1"                    # 默认：自动流水线
cargo run --release -p trit-cli -- prove "(x+1)^1000" "(x+1)^1000"                # 三模下相等（界 2^1001 装不下）
cargo run --release -p trit-cli -- prove --gf3 "..." "..."                        # 老三值后端
cargo run --release -p trit-cli -- prove --int "(x+1)^2" "x^2+2*x+1"              # Z[x,y,z,…]，整数恒等
cargo run --release -p trit-cli -- prove --int "(x+y)^2" "x^2+2*x*y+y^2"          # 多变量：交叉项
cargo run --release -p trit-cli -- prove --int "(x+y+z)^2" "x^2+y^2+z^2+2*x*y+2*x*z+2*y*z"
cargo run --release -p trit-cli -- prove --int "(x^2-1)/(x-1)" "x+1"               # 有理函数：交叉相乘
cargo run --release -p trit-cli -- prove --normalize "(x^2-1)/(x-1)"              # 化简：规范形 x + 1
cargo run --release -p trit-cli -- prove --normalize "(2*x+2)/(4*x+4)"            # 约去整数内容：1/2
cargo run --release -p trit-cli -- prove --mod-n 65537 "(x+1)^1000" "(x+1)^1000"   # Z/nZ：每步取模，1001 项不溢出
cargo run --release -p trit-cli -- prove --mod-n 5 "(x^2-1)/(x-1)" "x+1"        # 模 n 下的除法：交叉相乘
cargo run --release -p trit-cli -- prove "x^2" "x"                              # 赋值反例：x = -1
cargo run --release -p trit-cli -- prove --witness "(x+1)^2" "x^2+2*x+1"          # 只跑赋值网格：3 点判成恒等，退出 0
cargo run --release -p trit-cli -- prove --mod-n 5 --max-terms 10 "(x+y+z)^40" "(x+y+z)^40" # 显式模 n：861 项，超预算判不了
cargo run --release -p trit-cli -- prove --max-terms 100 "(x+y+z)^40" "(x+y+z)^40" # 预估 861 项，超预算降级
cargo run --release -p trit-cli -- prove --gf2 "(x+1)^128" "x^128+1"              # GF(2^8)[x]，不展开
cargo run --release -p trit-cli -- prove --int "(x+1)^128" "x^128+1"              # 证伪：x 的系数是 128
cargo run --release -p trit-cli -- prove --gf2 "(x+0x57)*(x+0x83)" "x^2+0xD4*x+0xC1" --cert cert.json
cargo run --release -p trit-cli -- prove --check cert.json                     # 只读证书复算
cargo run --release -p trit-cli -- prove --check a.json b.json c.json           # 多份：逐份 OK/FAIL，末尾汇总，任一失败退出 1
cargo run --release -p trit-cli -- prove --manifest certs.list                    # 按清单：每行一份路径，相对清单目录
cargo run --release -p trit-cli -- prove --check - < cert.json                 # `-` 读标准输入（只能单独用）
```

`--algebra` / `-a` 选 `kleene`（默认）、`lukasiewicz`、`bochvar`；不等价退出码为 `2`。
穷举默认在 >18 变量时报错并提示 `--symbolic`（`--max-vars N` 可调）。

默认不指定后端时走**自动流水线**：先代几个小整数找反例（`x, y, z ∈ {0, 1, -1, 2, -2, 3}`，
只代真正出现的变量），找到就直接证伪——这是整数上的硬结论，可以直接采信。没找到再用
`Z/nZ`（模 `2^61-1`）预筛，模 `n` 下不等就证伪；相等再上 `Z[x]` 整数展开。整数系数越过
`i128` 时先试三个互素模数（`2^61-1`、`2^61+1`、`2^61+3`，乘积约 1.2e55）：界装得下就直接
升回整数恒等，装不下就如实报「三个模数下都相等」；预估项数超过 `--max-terms` 时仍退回单模
的「模 `n` 下证成」。输出里的 `强度` 一行区分「整数恒等」与「模 n」，JSON 对应
`"strength": "integer"` / `"modn"`。降级不是概率判断：漏判上界按 `d/p` 计，所以文案只写
「模 `n` 下相等」，不写「几乎确定」。带除法的式子在预筛之前整条交给 `--int`，因为模展开不
直接支持除法——要判就显式加 `--mod-n`，走交叉相乘。

流水线里这一步是**抽样**：六个点碰巧相等推不出恒等，所以找不到反例不等于证成，只是
继续往下走。显式 `--witness` 不同——它先试完备网格（见下），铺得开就判完。

`prove` 判的是**多项式环**上的恒等式，不是布尔等价：`--int` 走 `Z[x…q]`，直接展开比系数；
`GF(3)[x]` 用平衡三进制系数（`2` 归一成 `-1`）；`--gf2` 走 `GF(2^k)[x]`（`k ≤ 8`，
`--width` / `--modulus` 可调）。三者强弱是**单向**的：`Z` 上成立推得出每个有限域上成立，
反过来不行——`(x+1)^128 ≡ x^128+1` 在 `GF(2)` 上是 Frobenius，在整数上 `x` 的系数就是 128。
有限域后端保持**未展开**，`^` 在商环里走快速幂，所以 `(x+1)^128` 不需要 129 项；
`--int` 必须展开，系数一旦越过 `i128` 就报 `Unknown` 并提示换后端，不猜。
退出码 `0` 证成、`2` 证伪、`1` 判不了；`--cert` 写出的证书自包含，`--check` 只读它复算。

`prove --normalize` 把单个表达式化简成规范有理式：分子和分母都在 `Z[x…q]` 上展开，按本原
伪余式序列约去多变量最大公因子与整数内容，并让分母首项为正；输出形如 `x + 1`、
`(x + 1)/(x + 2)`、`1/2`。分母恒为零或整数中间系数越过 `i128` 时如实报判不了，不猜结论。
展开前先按 `--max-terms` 预估项数；`--cert` 写出的证书带 `numerator` / `denominator` 项表，
`--check` 从原表达式重算规范形与两张表并逐项比对。详见
[docs/reference/PROVE-NORMALIZE.md](docs/reference/PROVE-NORMALIZE.md)。

多变量在 `--int` 和 `--mod-n` 上都成立：词法上是 `x` `y` `z` `w` `u` `v` `p` `q` 八个变量名、
指数 `u16`；`--int` 的系数是 `i128`、存储是稀疏表，`--mod-n` 每步取模、不碰 `i128`。
`gf2` / `gf3` 只认单变量 `x`，遇到 `y` / `z` 直接报错——**这不是还没做，是判断了不该做**：
对单个变量取模不成理想，Kronecker 代换又把次数从 `d` 抬到 `d^n`。真的要在有限域上判多变量
恒等，该走别的算法（逐点求值 + Schwartz–Zippel 之类），不在这个后端的范围。
显式 `--witness` 先试**完备网格**：沿表达式树给每个变量算一个次数上界（`Add` / `Sub` 取
`max`、`Mul` 相加、`^` 相乘；`/` 按通分后的 `(分子, 分母)` 对算，交叉相乘后取
`max(n_l + d_r, n_r + d_l)`），每个变量取 `d_i + 1` 个互异整数点（`{0, 1, -1, 2, -2, …}`，
幅值 `ceil(d_i/2)`，值小才不易溢出——取值列按次数**现铺**，没有「最多 20 次」的硬顶）。点数
`Π(d_i+1)` 落在预算内（默认 65536）就**全部跑完**：每点把两侧算成 `(分子, 分母)` 对、
交叉相乘判相等、`failed == 0`，即**有理函数恒等**，退出 0 并写 `kind = grid` 的证书——依据是
`d + 1` 个点定住一个 `d` 次单变量，逐变量归纳。两侧**结构相同**时差就是零多项式：直接给
0 次、1 个点，30 次也不用铺网格（`(x+y+z)^21 ≡ (z+y+x)^21` 换个变量顺序就不是同一棵树，
照旧铺 `22^3 = 10648` 点）。`(x^2-1)/(x-1) ≡ x+1` 在 `x = 1` 上是 `0/0`，
交叉相乘照样成立；但两侧分母在整片网格上都是零（`1/(x-x)` 这种）会拒绝——`0/0` 不是恒等。
有理求值一路约分，分母不会滚雪球。点数超预算，或有点求值溢出，就如实降级：退回原来的两轮抽样
（`{0, 1, -1}` 全变量，再给下标最小的前四个补 `{2, -2, 3}`），报「判不了」退出 1，不写证成。
`--witness-deep` 把网格预算放到 `6^8` = 167 万点（八变量 `^5` 实测 184 ms），代价是慢，换来别的后端都
判不了的式子也能一次判完。预算不止这两档：`--witness-points N` 直接点名（跟 `--witness` 一起用，
和 `--witness-deep` 同时给时以点数为准）——六变量 `^11` 要 `12^6 = 2985984` 点，两个档都装不下，
点名 300 万点就判完（实测约 0.4 s）。次数墙拆掉之后真正的天花板是**溢出**：`(x+y+z)^30` 的
网格铺得开（29791 点），但 `45^30` 顶爆 `i128`，只能如实报「判不完」。

规模是量出来的（`--int`，release，两边同一个式子）：`(x+y+z)^n` 到 `n=84`（3655 项）仍然证成，
`n=85` 在 `x^26*y^28*z^31` 项上撞 i128 上限。硬墙是**系数**，不是项数：`(x+y+z)^100`
只有 5151 项，照样判不了。八变量 `(x+y+z+w+u+v+p+q)^n`：`n=10` 19448 项 0.16 s、
`n=12` 50388 项 0.50 s、`n=14` 116280 项 2.2 s、`n=16` 245157 项 8.0 s、
`n=18` 480700 项 10.3 s / 269 MB，约 0.55 KB/项。默认 `--max-terms` 60000，八变量能到
`n=12`（50388 项、0.5 s / 35 MB），再往上要显式放大。

`--int` 还接受 `/`：`a/b ≡ c/d` 归约成 `a*d ≡ c*b`，所以它证的是**有理函数**恒等——
`(x^2-1)/(x-1) ≡ x+1` 成立，尽管左边在 `x=1` 处没有定义。这个区别是刻意的：证的是
「两边通分后是同一个多项式」，不是「两边都是处处有定义的函数」。分母恒为零的式子会
被直接拒绝，不会因为「交叉相乘两边都变成零」而被误判成证成。有限域后端不支持除法：
在那里 `1/x` 是求逆元，得先确定 `x` 取哪个元素，是求值层面的事，不是恒等式层面的。

`--mod-n N` 是 `Z/nZ[x…q]`：每步取模，所以 `(x+1)^1000` 能判——1001 项，全程不碰
`i128` 的边界；`(x+y+z)^100`（5151 项）也能判，而 `--int` 恰好在这条上撞 `i128`——
这是 `--mod-n` 真正补上的缺口。强弱方向决定结论怎么读：`Z` 上成立蕴含 `Z/nZ` 上成立，所以这里的
**证伪可以原样采信**（模 `n` 下不等，整数上一定不等），**证成默认只说明模 `n` 相等**，
不是整数恒等——除非系数界够小，把它补成整数恒等（见下）。模数不要求素数：`Z/4Z` 是环不是域，
多项式环上的恒等判定照样成立。
这一层**能出证书**，但 `kind` 是 `modn-expansion` 不是 `expansion`——两者共用会让 `--check`
分不清一张系数表是模 `n` 的还是整数展开的。除法走的是把 `a/b ≡ c/d` 归约成 `a*d ≡ c*b` 这条路
再展开，证书里用 `form: cross` 记下这一步。交叉相乘是**充分**条件，证的是有理函数恒等，
不保证分母为零处有定义；`Z/nZ` 在合数模下有零因子，交叉相乘也不必要。它也不解决什么：
`n` 选小了会和特征 `2` / `3` 的域一样漏判（`(x+1)^2 ≡ x^2+1` 在 `Z/2Z` 上成立），选大了它也
省不掉**项数**——`ModPoly` 仍要逐项装下每个中间乘积，省下来的只是**次数**。

系数界补的是「模下相等」和「整数恒等」之间那一格：交叉相乘两侧的系数 1-范数相加，
就是差的系数上界（`Add` 相加、`Mul` 相乘、`Pow` 乘方，逐节点估）。只要这个界小于模数，
差就只能全零——`c_i ≡ 0 (mod n)` 且 `|c_i| < n` 只剩 `c_i = 0`。`(x+y+z)^30 ≡ (z+y+x)^30`
的界是 411782264189298，小于 `2^61-1`，所以那条证成是**整数恒等**，不再是弱结论；
`(x+y+z)^38` 的界到了 2.7e18，越过 `2^61-1`，就退回「只是模下相等」。`--check` 会重算这条界，
所以证书不能靠改文案冒充整数恒等。

这条界把诚信区间钉在**约 37 次**（多项式；有理式按 `‖a‖₁‖d‖₁ + ‖c‖₁‖b‖₁` 收紧，约 18 次），
比 `--int` 的 84 次**弱**——它没有扩大能判的范围，只是让能判的那一段不再说错话。
要真正越过 `--int` 的 84 次，走多模数加法组合，单模数 `u64` 撑不到。

`--mod-n` 可以给**一列**模数（逗号隔开，或者把 `--mod-n` 写多次）。逐模展开，每个模数都要
证成才算数；只要有一个模数下不等，就退回单模的结论。强度靠**模数乘积**：几个两两互素的模数
下差都为 0，差就是乘积的倍数——乘积比系数界大，差还是只能全零。这条界的中间量会超过
`u128`（`2·3^81` 就顶不住），所以用 576 位整数算，装不下就如实退回弱结论。

实测三模 `2305843009213693951,2305843009213693953,2305843009213693955`（`2^61-1`、
`2^61+1`、`2^61+3`，两两互素，乘积约 1.2e55）：`(x+y+z)^114`（6670 项）的界是 4.9e54，
小于乘积，所以是**整数恒等**。`^115` 的 1.5e55 越过三模，补第四个模数 `2^61+15` 把乘积
撑到 2.8e73，边界 `^153`；再补第五个 `2^61+21`（6.5e91，边界 `^191`）、第六个 `2^61+57`
（1.5e110，边界 `^230`）、第七个 `2^61+65`（3.5e128，边界 `^268`）、第八个 `2^61+135`
（8.0e146，边界 `^307`）、第九个 `2^61+197`（1.8e165，边界 `^345`）。上限因此从 `--int` 的
84 次推到 **345 次**。自动流水线在 `i128` 溢出后按界挑模数个数：够就三模，不够依次补到
四模…九模，所以不写 `--mod-n` 也吃得到这一段；手写 `--mod-n` 的用处是换模数、看逐模展开表。
模数不必是素数（`--mod-n 5,7` 也行），但必须两两互素；不互素会被直接拒绝——乘积比最小
公倍数大，界就虚高，会把不是恒等的式子说成恒等。

多模证书的 `kind` 是 `modn-multi`：`moduli` 是一列，`lhs` 按模数顺序存**一张**表——证成时
两侧展开必然相等，`rhs` 不再重复存一份（旧证书里的 `rhs` 仍然接受），`--check` 逐模重算再比
这张表。落盘走紧凑 JSON（只有 `-f json` 打到终端时才缩进），`^114` 的三模证书约 518 KB
（3 × 6670 项 × 1 侧），比早先「双表 + 两格缩进」的 7.9 MB 小约 15 倍，可以直接进版本库。
指数向量只写到最后一个非零位——`(x+y+z)^114` 用不到 `w`/`u`/`v`/`p`/`q`，每项原本要写 5 个
零，现在 `[3,2,109,0,0,0,0,0]` 落盘成 `[3,2,109]`，单这一步省 24%；系数按 6 bit 一个字符编码
（base64url 字母表，旧证书的十进制整数仍然接受），19 位十进制缩成 11 个字符，再省 19%。
证书顶层带 `schema` 版本位（本版写 `5`，旧证书按 `1`/`2`/`3`/`4` 读），`--check` 先认它再分派
后端，认不出的版本直接拒绝。加 `--cert-digest` 时 `certificate.tables` 写 `sha256`，`lhs` 换
成每模数一条「项数:十六进制摘要」（单模就一条）：`^114` 三模从 518 KB 掉到 **752 B**、单模从
173 KB 掉到 **462 B**；项数前缀让「多/少一项」和「改一个系数」分开报，旧式纯摘要证书照认。
代价是复核只剩「哪个模数对不上」，可验证性退到 SHA-256 的抗碰撞性（默认仍落完整表，逐项可指名）。
自动流水线降级成「模 n 下证成」时同样认这个开关（`^40` 被 `--max-terms` 卡住：38 KB → 452 B）；
整数展开证书必须落完整系数表，给 `--cert-digest` 会打一行「已忽略」的警告。开关只管模 n 证书：
`--gf2`、`--gf3`、`--witness` 的证书没有项表（418 / 610 / 202 B，比摘要证书还小），组合在参数层直接拒。
每个模数各开一个线程展开（`^114` 三模约 0.4 秒），结果与「第一个不
成立的模数」仍按模数顺序定，不随线程完成顺序漂移。`--check` 用同一套并行展开复核（六模
`^230`、七模 `^231` 证书都在 6 秒上下，八模 `^269` 9.8 秒比生成还快；九模 `^345` 的 60031 项
让复核也要 30 秒，与生成持平），并且不受生成时 `--max-terms` 的约束——上限只管生成，复核该
照实算。

`--max-terms N`（默认 60000）管的是**展开规模**：展开前沿表达式树累加各项的单项式
个数（`a+b` 相加、`a*b` 相乘、`a^n` 按平方-乘逐轮模拟），每一步再用组合上界压住
（齐次 `C(d+v-1, v-1)`，非齐次 `C(d+v, v)`），超了就不展开。不按整体次数直接套
这两个公式，是因为 `(x+y+z)^10 + 1` 实际 67 项、按整体次数会被估成 286：一个 `+1`
就让非齐次上界生效，多出来的项全是虚报。`--int` 与显式 `--mod-n` 这两条都受它约束，
报「判不了 … 预估展开 N 项，超过 --max-terms M」并退出 1；自动流水线降级、
退出 0。项数在预算内但系数爆 `i128` 时先试三模，仍装不下才退回单模弱结论；反过来说，
超预算也不代表式子证不了，只是这一层不替它展开。三模这一步本身受 `--max-terms` 约束。

`--witness` 把赋值这一层单独拎出来当后端：网格撑得起就判完——证成退出 0（`kind = grid`
的证书，`--check` 按同一网格重算，并且次数是从源码重新算的，改小次数骗不过去），证伪退出
2；网格撑不起就只报抽样（「这些赋值点上两侧都相等」）或如实报溢出了多少点，退出 1。
`(x+1)^2` 与 `x^2+2*x+1` 现在三阶点就对完了：3 点，退出 0。它和 `--gf2` / `--gf3` /
`--int` / `--mod-n` 互斥：点了名就只跑这一层，不再自动往下走。

自动流水线的模 `n` 预筛**不**受 `--max-terms` 约束，这一点是刻意的：预筛是降级结论的
保底来源，它若也因超预算拒，`--max-terms 100 "(x+y+z)^40"` 就一句结论都给不出。但预筛
有自己的硬上界 **1e8 次项配对**：超过就输出「判不了 … 超过上界 1e8」并退出 1，不替用户
展开。按配对量而不是项数，是因为项数只是**结果表**的规模：release 构建下 `(x+y+z)^100`
（5151 项）0.22 秒、`(x+y+z)^200`（20301 项）2.97 秒，而 `(x+y+z)^500`（125751 项）两分钟
还没跑完；三者的配对量约 1.9e6 / 2.8e7 / 1.1e9，按 1e7 次/秒折算与实测对得上。内存全程
只占十几 MB，所以这条闸挡的是「时间」，不是「内存」。项数仍会作为读数报出来。

## 二进制 ↔ 三值：零开销

双导轨 `(ones, unknowns)` 是**进程内表示**：`(0,0)=False`、`(1,0)=True`、`(0,1)=Unknown`，禁止 `(1,1)`。
它**不是**跨语言/持久化的字节协议：没有头部、版本、字节序或 padding 约定；CLI 的 JSON 也没有 `schema_version`。
需要跨进程交换时请显式定义自己的格式，不要把 `Vec<u64>` 的内存布局或 Serde 枚举标签当协议。
二进制数据就是 `unknowns` 缺失：

- `Ternary::from_bool` / `to_bool`：标量边界；
- `TriBit::from_binary(u64)` / `as_binary()`：64 路位并行的零开销桥；
- `TriVec::from_binary(Vec<u64>, len)`：**接管**位平面（多余字截断、尾部掩码），不复制、不分配 unknown 平面；
  只有写入 `Unknown` 时才惰性分配第二平面。

实测（1,048,576 元素，release，同机单次；`cargo run --release -p trit-core --example bulk_bench`）：

| 操作 | 耗时 | 吞吐 |
|---|---|---|
| `bool[] -> TriVec` 打包 | 0.65 ms | 1.62 G elem/s |
| K3 `AND`（位并行） | 0.033 ms | 31.9 G elem/s |
| `TriVec -> bool[]`（纯二值） | 0.97 ms | 1.08 G elem/s |
| `from_binary` 二进制视图 | 0.002 ms | 仅 move，无复制 |

## 资源预算与质量数据

所有子命令支持全局 `--timeout-ms N`：把本次调用重新执行为子进程，超时后杀掉并退出 **124**。
这是**进程级硬超时**（能兜住整个 ATPG/验证/REPL），不是单故障取消；子进程用
`TRIT_TIMEOUT_CHILD=1` 跳过二次包装。

所有入口共用 `trit_core::Limits`（默认：深度 256 / 节点 100 000 / 枚举 12 变量 / 100 万行）：

- 解析器在**构造 AST 的过程中**扣节点预算：右结合蕴含链、扁平二元链、`!` 链与深括号
  都受深度上限约束；输入文本超过 1 MiB 在转 `Vec<char>` 之前拒绝。
- `check_expr` 迭代遍历 AST；`Evaluator::assignment_count` / `chunk_planes` /
  `evaluate_within` 用 checked 计数与行数上限，不用饱和值冒充精确赋值数。
- `truth_table_within` / `eval_within` / `equivalent_within`：`trit-eval` 的带预算版本；
  Belnap `table_within` / `equivalent_within` 与电路 `combination_count` 使用同一套错误类型。
- SAT / BDD / 策略入口先 `check_expr`（在收集变量之前）再编码，超限返回结构化
  `Limit`／`BudgetExceeded` 错误；策略展开在分配大子树之前扣节点预算。
- CLI 在默认值上收紧：`table` / REPL 与 WASM 只允许 10 个变量，网表分析最多 10 个主输入。

**可复算的质量数据**：`scripts/mutation_check.py` 的登记表（`scripts/mutants/*.json`）现有 **958**
条关键规则的单点文本变异，逐条跑对应回归（复算：`python -c "import json,glob;print(sum(len(json.load(open(f,encoding='utf-8'))) for f in glob.glob('scripts/mutants/*.json')))"`）；
fuzz 目标 8 个（netlist / verilog / atpg / blif / aiger / expr / policy / netlist_json）；
测试矩阵覆盖 Linux / Windows / macOS 三平台 + MSRV 1.101 + wasm32。贡献流程见
[CONTRIBUTING.md](CONTRIBUTING.md)。

**对比与测量的规则**见 [`docs/positioning/TERNARY-BOUNDARIES.md`](docs/positioning/TERNARY-BOUNDARIES.md) §6/§7：
任何对比必须同时给二进制基线（同机 f32/f64 或 1-bit 二值），并写明省的是带宽还是指令数；
负结果统一记在 [`docs/results/LESSONS.md`](docs/results/LESSONS.md)。

## fuzz 与基准

- 结构生成属性测试（CI 每次跑）：`cargo test -p trit-core --test structure`
  —— 任意 AST 经 `to_infix` 往返后结构/深度不变；扁平链与右结合蕴含链在深度预算边界精确接受/拒绝；
  任意文本只返回 `Ok/Err`。策略侧另有 `expand_budget_is_exact_*` / `expand_depth_is_enforced`。
- 稳定版 smoke（CI 每次跑）：
  - `cargo test -p trit-circuit --test fuzz_smoke` —— 网表/Verilog/BLIF/AIGER/JSON 变异输入的解析往返、
    坏电路导出不 panic、随机电路 ATPG 覆盖不变量；
  - `cargo test -p trit-policy --test fuzz_smoke` —— 随机 JSON 与结构生成策略只返回 Ok/分类错误。
- 覆盖率引导 fuzz（`fuzz/`，cargo-fuzz，需要 nightly）：`parse_netlist` / `parse_verilog` /
  `atpg` / `blif` / `aiger` / `expr` / `policy` / `netlist_json`。
  Windows 上需要 clang-cl + MSVC 才能链接 libFuzzer；CI 不构建这一层。
- 覆盖率引导 fuzz（需要 nightly + cargo-fuzz）：

```bash
cargo install cargo-fuzz
cargo +nightly fuzz run parse_netlist
cargo +nightly fuzz run parse_verilog
cargo +nightly fuzz run atpg
cargo +nightly fuzz run blif
cargo +nightly fuzz run aiger
```

- 基准：`bash scripts/bench.sh`（release；本机 Windows 一次读数，仅供参考）：

| 项目 | 迭代 | per iter |
|---|---|---|
| netlist parse（32 门链） | 2000 | 7.3 µs |
| verilog parse（32 级 assign） | 2000 | 20.8 µs |
| timing analyze | 2000 | 43.7 µs |
| map nand-only | 500 | 73.1 µs |
| map timing-driven | 500 | 65.7 µs |
| atpg（6 输入链） | 50 | 81.1 µs |

## 符号化等价（SAT）

每个 trit 用两根布尔导轨，按所选代数的真值表逐门加子句，K3/Ł3/B3 共用编码。
等价判定 = 断言两个根不相等，UNSAT 即等价；SAT 时从模型还原反例。

同机单次（n 个变量的 AND 链与自身比较）：

| 变量数 | 穷举 | `--symbolic` |
|---|---|---|
| 12 | 0.05 s | 0.016 s |
| 18 | 12.6 s | 0.016 s |
| 20 | 护栏报错 | 0.017 s |
| 50 | 不可行 | 0.020 s |
| 100 | 不可行 | 0.025 s |

纯二值公式可声明 `--binary-all`（或 `--binary a,b`）：二值子图走经典 CNF，不再付 18 条三值子句。
100 变量 AND 链实测：**3866 → 598 条子句，0.028 s → 0.0147 s**；`--stats` 打印编码规模。

反例编号与 `decode_assignment` 的约定一致。

**反例最小化**（`--minimize`）：从完整模型出发，逐个试删变量；用“断言两边相等”的对偶编码检查，
删掉后若仍可相等就必须保留。得到的是**充分**部分反例——未列出的变量在各自域内任取，两边仍不相等；
不会退化成“只保证存在某个补全”的空反例。

## 技术映射（`trit map`）

默认把 AND/OR/NAND/NOR/NOT/BUF/经典 XOR 降到 NAND + 常量。三值强加 `Xor` 需要 X 检测单元，明确拒绝。

```bash
trit map design.net --to verilog
```

给单元库时按时序选实现：每个门在「直接单元」与「NAND 展开」之间取到达时间更短者
（拓扑序上的最长路径 DP，关键路径最优）；`--area-first` 改成面积优先（单元 `area`，
未声明按 1，因此旧库等价于单元数最少）。

```bash
trit map design.net --cells cells.json --to verilog
trit map design.v --from verilog --cells cells.json --area-first
trit map design.net --cells cells.json --load-delay 2   # 扇出按负载延迟参与选实现
```

`cells.json` 是「门类型 → 延迟 / 面积」的对象；没列出的类型视为库里没有该单元
（与 `timing --library` 的 `default_delay` 语义不同）。值可以是数字，也可以是
`{delay, area}` 或按输入引脚（Liberty 的 `A1`/`A2` → `Y`）给弧延迟的
`{delay, arcs, area}`；`area` 省略按 1：

```json
{ "NAND": 1, "AND": {"delay": 3, "arcs": [1, 4], "area": 2}, "OR": {"delay": 5, "area": 1}, "XOR2": 4 }
```

`arcs` 的长度必须等于门元数；`delay` 省略时取弧最大值，只用于不区分引脚的粗估。
直接单元与 NAND 展开都按各自输入引脚的弧算到达时间，所以慢弧会改变实现的取舍。

## 设计检查（`trit check`）

一条命令跑：结构校验 → 时序（关键路径/违例）→ X 传播统计 → ATPG 覆盖率；
`--min-coverage` 与 `--clock` 是失败条件，任一不满足退出码 1。

```bash
trit check design.v --from verilog --clock 10 --min-coverage 0.9
trit check design.net --clock 4 --library cells.json --format json
```

## 时序估算（`trit timing`）

组合、单位延迟的 STA-lite：默认输入到达 0，每个非常量门加 `--delay`（默认 1），
`--clock N` 给出周期时按反向传播算 required/slack，负 slack 记为违例。

`--constraints io.json` 给 I/O 时序约束；未列出的输入按 0，未列出的输出按 `--clock`
（省略 clock 时按关键路径）。`--paths` 也从输入到达时间开始计：

```json
{ "input_arrival": { "a": 2 }, "output_required": { "y": 10 } }
```

```bash
trit timing design.net --clock 10 --constraints io.json
trit timing design.v --from verilog --delay 2 --format json
trit check design.net --constraints io.json --min-coverage 0.9
```

`--library cells.json` 可按门类型给延迟（`{"default_delay":1,"delays":{"AND":2}}`），优先于 `--delay`；
库里也可写 `"load_delay": N`，或直接用 CLI `--load-delay N`：每个扇出（门输入引用）追加 N 周期。
按输入引脚给弧延迟用 `arcs`（键同样是门类型短名，长度等于门元数）：

```json
{ "default_delay": 1, "load_delay": 0, "arcs": { "AND": [1, 4], "NOT": [2] } }
```

有 `arcs` 的门类型按「输入到达 + 该引脚弧延迟」取最大值，再追加负载延迟；没有的仍走
`delays` / `default_delay`。`trit check --library` 使用同一份模型。
`--paths N` 列出最慢的 N 条路径（信号序列 + 延迟）；JSON 里是 `paths`。

`--sdf file.sdf` 直接读 SDF 的 IOPATH 延迟（与 `--library` 互斥）：

- 只取 `(CELL (CELLTYPE ...) (DELAY (ABSOLUTE (IOPATH ...))))`；rise/fall、`min:typ:max`
  都取**最坏值**，`COND` 条件弧并入同一 celltype，最后**向上取整**为整数周期。
- **per-instance**：`(INSTANCE u1)` 对齐层级展开后的门实例（`Gate::instance`，如 `u1` / `u1.u2`），
  该实例的所有 IOPATH 取最坏值，优先于 celltype；SDF 带顶层前缀（`top.u1`）也接受。
  匹配不到时才回退到按 celltype（`AND2` / `NAND3` / `INV` / `BUF` ...）的最坏值；
  `XOR`/`XOR2`/`XOR3` 一律映射经典异或（Verilog `xor` ⇒ `XorClassic`）；三值强加门
  没有对应的 SDF 单元名，不会靠 celltype 静默套用。
- 仍未保留**引脚级**差异（实例内 rise/fall/条件弧合并成一个最坏值）；`TIMESCALE` 不换算，
  SDF 未覆盖的门类型回退到 `--delay`。
- 未知 celltype（如触发器）忽略；一个可识别延迟都没有时明确报错。
- 这是 **SDF-lite**：用于把综合/布局后的延迟粗注进 STA-lite，不是签核级 SDF 语义。

## BDD 引擎（`--bdd`）

第三条等价路径：把双导轨直接建成 BDD，差集 BDD 为 false 即等价。BDD 是 canonical 的，
二值变量只建一根导轨；`--stats` 打印差集节点数。与 SAT 互斥（`--bdd` / `--symbolic` 二选一）。

同机单次（n 个变量的 AND 链与自身比较）：

| 变量数 | SAT | BDD |
|---|---|---|
| 50 | 0.022 s | 0.025 s |
| 100 | 0.028 s | 0.047 s |
| `(a & b) \| (c & d)` | 0.016 s | 0.016 s |

结论：这批结构化小公式上 SAT 略快；BDD 的价值在 canonical 表示与可枚举/可组合的图结构，
不是“无条件更快”。变量顺序、函数结构都会影响 BDD 规模，极端函数会指数爆炸——按基准选引擎。

变量顺序可用 `--bdd-order` 选：`appearance`（默认）、`reverse`、`frequency`、`frequency-asc`、
`best`（试四种取差集 BDD 节点最少者）。`--stats` 会打印所选顺序与节点数。
BDD 节点预算默认 100 万（`BddLimits::default()`）。这是**软限额**：每次运算返回后检查
`Bdd::size()`，超过即返回 `BddError::BudgetExceeded`；单次 `apply`／量化内部的峰值仍可能
高于上限。需要硬内存/CPU 上界时，把求解放进有资源限制的进程或 worker。
量化结果的 `try_is_valid` / `try_counterexample` 会把查询产生的中间 BDD 也纳入检查。
库调用可用 `equivalent_bdd_with_limits` 收紧，或 `BddLimits::UNLIMITED` 关闭。
CLI 的 `equiv` / `quantify` / `verify --engine bdd` / `count --crosscheck` 都支持 `--bdd-max-nodes N`（0 表示不设上限）。

## 量化（`trit quantify`）

`--bdd-order` 与 `equiv` 相同（appearance / reverse / frequency / frequency-asc / best）；
`best` 试四种排序取量化 BDD 节点最少者，JSON 里输出 `bdd_order`。

对三值变量做存在/全称量化。量化的对象是 **trit**（`{0,1,X}`），不是两根布尔导轨：

- `∃x. f`：存在某个合法 trit 取值使 `f` **确定为 True**；
- `∀x. f`：对所有合法 trit 取值 `f` 都确定为 True；
- `--binary x` 把该变量的量化域收窄到 `{0,1}`；自由变量始终按三值域约束。

```bash
$ trit quantify "a & b" --vars a
可满足：∃{a}. a & b  [kleene / bdd-quantify]
见证：b=1

$ trit quantify "a | !a" --vars a --kind forall
不恒真：∀{a}. a | !a  [kleene / bdd-quantify]
反例：（空）

$ trit quantify "a | !a" --vars a --kind forall --binary a
恒真：∀{a}. a | !a  [kleene / bdd-quantify]
```

性质成立退出 `0`，不成立退出 `2`；`--json` 输出 `satisfiable` / `valid` / `free` /
`witness` / `counterexample` / `nodes`。被量化变量已被消去，见证与反例只含自由变量。
省略 `--vars` 即量化全部变量，结果退化为一个布尔判定。

## 模型计数（`trit count models`）

把表达式编成双导轨 CNF，用带单元传播 / 分量分解 / 规范形缓存的 DPLL **精确计数**使
`expr` 取目标值的赋值个数（目标是 `true` / `false` / `unknown` 三选一）。`--crosscheck`
再跑两条**独立**路径复算：穷举（`3^n`，只适合小域）与双导轨 BDD（节点预算拦下时报"拒"，
不算不一致）。

```bash
$ trit count models "a & b"
模型数 a & b = 1  [kleene / cnf-dpll，节点 9、分支 4、分解 0]

$ trit count models "a | b" --binary a
模型数 a | b = 4  [kleene / cnf-dpll，节点 5、分支 2、分解 0]

$ trit count models "a & b" --target unknown --crosscheck
模型数 a & b = 3  [kleene / cnf-dpll，节点 9、分支 4、分解 0]
对拍：穷举 3 ｜ BDD 3 ｜ 三路一致 是

$ trit count models "a | b" --bdd-max-nodes 1 --crosscheck
模型数 a | b = 5  [kleene / cnf-dpll，节点 9、分支 4、分解 0]
对拍：穷举 5 ｜ BDD 拒（BDD 节点数超过上限 1）｜ 三路一致 否（预算拦下 BDD 时也是正常）
```

`--binary a` 把 a 的域从 `{F,U,T}` 收到 `{F,T}`，所以 `a | b` 从 5 降到 4；
`--constraints "!a"` 要求约束先取 `True`，此时 `a & b` 数到 `0`（三路一致）。
这些数都由穷举独立复算，见 `crates/trit-cli/tests/count_cmd.rs`。

## 四值（Belnap，opt-in）

`trit belnap` 是 K3/Ł3/B3 之外的另一套语义：`T` / `F` / `B`（both）/ `N`（neither）。
它不改变三值的任何行为，只存在于 `trit-belnap`。

```bash
trit belnap eval "a & b" -s "a=N,b=B"     # F：neither 与 both 冲突
trit belnap table "a & b"                  # 16 行
trit belnap equiv "!(a & b)" "!a | !b"     # 等价（4^2 = 16 组全等）
trit belnap equiv "a | !a" "1"             # 不等价，反例 a=N，退出码 2
```

- `∧`：`t = t₁∧t₂`、`f = f₁∨f₂`，所以 `N ∧ B = F`；`∨`：`t = t₁∨t₂`、`f = f₁∧f₂`，所以 `N ∨ B = T`。
- 蕴含取 `¬a ∨ b`；等价取 `(a ⇒ b) ∧ (b ⇒ a)`。
- `⊕` 在 FOUR 下没有公认定义，这里取 `¬(a ⇔ b)`（`B ⊕ B = B`），不要按经典异或理解。
- 表达式常量 `X` 映射为 `N`，`B` 只能通过赋值/真值表枚举出现。三值双导轨禁止 `(1,1)`，四值正是放开它。
- 真值表最多 6 个变量（4^7 = 16384 行），等价判定最多 8 个变量。

## WASM Playground

`playground/` 是浏览器端的同一套 Rust 引擎（`trit-wasm`，wasm-bindgen）。
三值面板支持求值 / 真值表 / 等价，四值面板支持 Belnap 求值、真值表与等价判定（反例给出 B4 赋值）；另提供网表 ATPG 面板，输入 `input` / `output` / `gate` 网表并选择语义，输出覆盖率与测试向量。

```bash
rustup target add wasm32-unknown-unknown
wasm-pack build crates/trit-wasm --target web --out-dir ../../playground/pkg
python -m http.server 8765 --directory playground
# 打开 http://127.0.0.1:8765/
```

`playground/pkg/` 是生成物，不入库；CI 会构建并在真实浏览器里验证前端。

浏览器面验证（零 npm 依赖；自动发现 Edge/Chrome 矩阵 + 原生/WASM 差分 + DOM 场景 + 固定种子随机交互/LTL 状态机属性 + 键盘无障碍/性能预算 + 反向变异门）：

```bash
node playground/verify/cli.mjs --build --repeat 2 --mutation
```

论文/技术依据、四层结构与不证明边界见
[`docs/engineering/FRONTEND-VERIFICATION.md`](docs/engineering/FRONTEND-VERIFICATION.md)。

## 网表

`trit circuit examples/and_gate.net`：输出含 `X` 的输入组合数、各输出值域、冗余输入与 stuck-at 不可测故障。
只支持组合逻辑，不做时序/时钟。

### 多模块与实例（标量 / `[N:0]` / `[0:N]` 向量）

`parse_verilog` 支持一个文件里多个 `module` 与模块实例：

- 连接支持 `.port(signal)` 与按端口顺序的位置连接；端口必须全部连接，重复连接报错；
- 必须有且只有一个未被实例化的顶层模块；未知模块、递归、多顶层、重复实例名都返回错误；
- 支持标量与 `[N:0]`、`[0:N]` 向量端口；向量端口只能连接同宽度的整条 bus，按位展开；
  跨方向连接按**位序**映射（Verilog 左界是 MSB），宽度不匹配或把向量端口接到单比特都会明确报错；
  单模块且无实例时保留原有完整向量行为；
- 展开后的内部信号名加 `实例名__` 前缀；与用户信号冲突时显式报错，不静默复用；
- **参数化模块（受限子集）**：模块头 `#(parameter W = 8, ...)`、实例覆盖 `#(.W(4))` 或
  `#(4)`；`W-1`、`W*2`、`(W+1)/2` 等整数表达式可用于位宽/下标/连接。每个参数组合生成
  独立模块副本（上限 256），参数名不得与信号名混用。模块体里的 `parameter`/`localparam`、
  `signed`/实数/字符串参数、参数化端口类型都不支持；
- 门数上限 10 万、嵌套 256 层，均在展开过程中检查，不是展开完再判。

库侧 `trit_circuit::analyze_faults` 只做故障分析，不做 `3^n` 输出域枚举。
`trit atpg examples/and_gate.net`：对每个门引脚的 stuck-at 故障生成**二进制**测试向量（贪心集合覆盖），
输出覆盖率、向量数与不可测故障。可测性判定基于 `2^n` 二进制向量；`X` 输入不是物理测试向量，不计入。
不可测故障会标注原因：`redundant`（固定该引脚不改变门输出）、`unobserved`（到不了主输出）、
`masked`（到得了但被遮蔽）。
每个向量标出可压缩为 X 的输入位，并按 X 合并压缩：两个向量若存在一种填充能覆盖“删掉它们后会失去”的故障，
就合成一个。`inputs` 始终是选定的具体填充，`--format csv` 导出也用这组 0/1；table 里的 `b=X` 只是压缩位，
不能任意重填。JSON 里是 `dont_care` / `dont_care_bits` / `input_bits` / `merged` / `x_coverage`，
其中 `x_coverage` 是“由含 X 向量覆盖的可测故障 / 可测故障”。
覆盖率同时按门类型拆分（`按门类型：AND 4/4（100.0%）…`），JSON 里是 `by_gate_kind`。
`--format csv` 导出 `pattern,<输入…>,covered`，便于喂给外部仿真器。
主输入 ≤ 8 且 故障数 × `2^n` ≤ 50000 时会枚举全部向量再做贪心覆盖（`exhaustive`），否则退回每个故障的首个见证。
故障数 ≤ 64 且向量数 ≤ 256 时再跑精确最小覆盖（`optimal`，DFS + 下界剪枝，10 万节点预算）。

### SAT ATPG（>16 输入）

`trit atpg design.net --sat`：对每个门引脚故障构造 good / faulty 两份 CNF，要求至少一个主输出不同。
SAT 给出测试向量；UNSAT 证明不可测（原因记 `proven`）。上限 **64 个主输入**（`Fault.witness` 是 `u64` 掩码）；
≤10 输入的枚举 / 贪心路径保持不变。SAT 路径不做 X don't-care 压缩（`x_coverage = 0`），也不证明测试集最小。
`GateKind::Xor` 按所选代数编码：Ł3 在 0/1 上退化为 OR，K3/B3 退化为 AND。
当前未设单故障求解超时；极端难例可能长时间运行。

`--jobs N` 按故障并行求解（`0` = 自动取可用并行度，`1` = 串行，默认 `0`）。默认路径每个线程
独立建 CNF/solver，结果按原故障顺序合并，所以 JSON/CSV 与串行**逐字段一致**；wasm32 强制串行。
拓扑序/结构校验只算一次并复用于每个故障。

大规模用 `--shared-cnf`：每个 worker 只建一份 good/faulty CNF，用 selector 逐故障激活，
按 512 个故障切块（避免单个 solver 的 selector 过多）。覆盖率和可测性不变，但**见证向量
可能与默认路径不同**（仍是有效测试）；默认路径保持稳定见证。

可复现测速：`cargo run --release --example parallel_atpg [门数]`（本机 24 线程、16 输入）：

| 路径 | 800 门 | 3000 门 | 10000 门 |
|---|---|---|---|
| 默认逐故障，串行 | 2.5 s | 34.4 s | 未跑 |
| 默认逐故障，jobs=8 | 0.37 s | 4.68 s | 未跑 |
| `--shared-cnf`，串行 | 2.1 s | 30.8 s | 未跑 |
| `--shared-cnf`，jobs=8 | 0.08 s | 0.26 s | **2.6 s（40k 故障）** |

（优化前 800 门串行 6.6 s；复用拓扑序后 2.5 s。绝对值与机器相关，CI 不设性能阈值。）

### 桥接故障（`trit bridge`）

把两条网络短路建模为 **wired-AND**（都拉到 0）或 **wired-OR**（都拉到 1）：只有当某个
二进制向量下两条网络取值不同、且短路后某个主输出与正常值不同时，才算可测。取值相同的
向量不会暴露桥接，不计覆盖。

`--sat`：逐桥接构造 good / faulty CNF，要求两端在 good 下取值不同且至少一个主输出不同；
SAT 给出见证，UNSAT 证明不可测。支持 **≤64 个主输入**；默认枚举路径仍是 ≤10。
同样支持 `--jobs N` 按桥接对并行，输出与串行一致。

`--pairs` 给桥接对 JSON（`mode` 可写 `and`/`or` 或 `wired-and`/`wired-or`）：

```json
[{"a":"n1","b":"n2","mode":"and"},{"a":"a","b":"b","mode":"or"}]
```

```bash
trit bridge design.net --pairs bridges.json
trit bridge design.v --from verilog --format json
```

省略 `--pairs` 会枚举主输入/门输出之间的全部配对（每对展开 AND/OR 两种），`--max-pairs`
（默认 128）限制数量。默认枚举路径 CLI 上限 10（`--sat` 支持 ≤64）；库侧规模
`对数 × 2^n > 1,000,000` 时拒绝；
空列表直接失败，不会把“没检查”报成通过。这是**逻辑级静态模型**：不建模模拟电阻、竞争、
延迟或布局邻近性；短到自身输入的桥接按静态强制值处理，不代表真实振荡行为。
JSON 输出含每对的 `testable`/`witness` 与测试向量 `patterns`。

`trit map` 拒绝把三值强加 `Xor` 导出成 Verilog `xor`（会改变语义）；多输入 `nand/nor/xnor` 按原语语义
先合并再取反，临时信号在全模块内唯一。`check` 在无法运行 ATPG 时，若用户给了 `--min-coverage` 则直接 FAIL，
不会把“未检查”当 PASS。

`trit netlist design.aag --from aiger --to text` 读 AIGER **ASCII** 组合子集（头部必须是 `aag`，
`aig` 是二进制格式、显式拒绝；`L = 0`；字面量奇偶取反，`M/I/L/O/A` 头部校验；拒绝时序）。`--to aiger` 把组合网表编码成 AND + 取反：AND/NAND/OR/NOR/XOR
都会展开，BUF/NOT 用字面量取反表达。AIGER 同样是二值格式，只在 0/1 激励上保证往返等价。

`trit netlist design.blif --from blif --to text` 读 BLIF 组合子集（`.model` / `.inputs` / `.outputs` /
`.names` cover / `.end`；拒绝 `.latch`）。`--to blif` 反向导出：`AND/OR/NAND/NOR/NOT/BUF/经典 XOR`
写成 `.names` 真值表，三值强加 `Xor` 与 `X` 常量拒绝。BLIF 是二值格式，往返等价只对 0/1 激励保证。

单向量传播（不枚举 3^n）：`trit circuit examples/and_gate.net --assign "a=X,b=0"`。
输出每根信号取值、主输出上 `X` 的来源主输入，以及被遮蔽的门（`X & 0 = 0`、`X | 1 = 1`；
Ł3 的 `X ⊕ X = 1` 也算“确定”）。`--assign` 必须给全所有主输入，缺一个直接报错。

库里的 `propagate_exact` 做相关性感知的精确 X 传播：把每个 `X` 当作未知的 0/1，枚举所有
完成再合并可能值；`a & ~a` 在 `a=X` 时得到 `0`，而不是单遍 Kleene 的 `X`。未给的主输入按
`X` 处理。未知输入数为 `k` 时要 `2^k` 次完成，超过预算返回保守的单遍结果并标记 `exact=false`。

同一套解析在库里：`trit_circuit::netlist::parse_netlist` / `to_netlist`（可往返）。
结构化 Verilog 子集：`trit netlist design.v --from verilog --to text`。支持原语与 `assign`
的 `~ & | ^` 与 `~^`/`^~`（`assign` 里的 `^` 按 Verilog 语义映射为经典异或），以及
**多比特端口**：`input [3:0] a;` / `output [1:0] y;`、位选 `a[3]`、拼接 `{a, b}`、
等宽逐位向量赋值 `assign y = a & b;`，以及尺寸常量 `<width>'<b|o|d|h><digits>`
（如 `4'b1010`、`8'hFF`、`4'd9`，支持 `_` 分隔与 b/o/h 的 `x`/`z`）。
内部按位展开成 `a[3]`… 这类单比特网，声明宽度保留在 `Circuit.buses`
（`Bus { name, width, ascending }`）；导出按声明宽度与方向重组，JSON 往返保留，也允许只建模向量的部分位。
支持 `[N:0]` 与 `[0:N]`（左界为 MSB）范围的组合逻辑，拒绝时序、其它范围、复制语法 `{2{a}}`、位宽不匹配
与未声明向量的非连续位；`always/reg/initial` 一律拒绝。
`trit netlist design.v --from verilog --to verilog` 可做向量端口往返。
格式互转：`trit netlist design.net`（text → JSON），`trit netlist design.json --from json --to text`。
JSON 带 `format: 2` 版本字段（2 起记录向量方向）；缺少 `format` 的旧文件按 0 读取，
`format: 1` 仍接受（按降序解释），更高版本会被拒绝。
网表指令：`input` / `output` / `gate <AND|OR|XOR|NAND|NOR> <a> <b> <out>` / `not <a> <out>` /
`buf <a> <out>` / `const <0|1|X> <out>`。`examples/x_mask.net` 是 `X & 0`、`X | 1` 遮蔽的最小例子。
同一信号被多个源驱动、或主输入重复声明，都会在分析前报错。

## 构建期验证（`trit verify`）

把决策表写成 JSON，断言必须在**所有合法赋值**上恒真；失败时给出一个完整赋值模型作为反例
（有效点反例，但**不做最小化**），退出码 1。`binary` 只允许原始变量；定义名不能是
`X`/`True` 这类保留 token，未引用的定义循环也会在展开前被拒绝。

```json
{
  "algebra": "kleene",
  "binary": ["infeasible", "contended"],
  "definitions": { "reject": "infeasible | (hopeless & contended)" },
  "assertions": [
    { "name": "硬约束", "expr": "infeasible => reject" },
    { "name": "空槽不拒", "expr": "(!contended & !infeasible) => !reject" }
  ]
}
```

```bash
$ trit verify examples/policy.json
OK     hard constraint: infeasible must reject
OK     free slot must not reject on unknown hopelessness
2 条断言，0 失败  [sat]
```

- `binary` 里的变量只在 0/1 上取值；其余变量按三值（含 X）检查——所以断言比二值布尔更强。
- 可选 `assumptions`：前提必须同时**可满足**，断言只在满足前提的赋值上检查；前提不一致直接判错。
  注意前提不会把 X 变成 0/1，需要二值语义就写进 `binary`。
- `--engine bdd` 切 canonical BDD；`--jobs N` 并行检查断言（0=自动，1=串行；结果顺序不变）。
  前提只检查一次，断言之间互不依赖；`--json` 给 CI 用。本机 2000 条小断言：0.19 s → 0.07 s（8 线程）。
`--bdd-order` 可选 appearance（默认）/ reverse / frequency / frequency-asc / best，仅 `--engine bdd` 生效；
`best` 会跑四种排序，取断言 BDD 节点总数最少的一组。
- 可复用 Action（在目标仓里）：

```yaml
- uses: actions/checkout@v4
- uses: bfxh/trit/action@main
  with:
    policy: policy.json
    engine: sat
```

首次运行会从源码构建 `trit`；生产建议 pin 到 tag/SHA。

## 范围

- 三进制红利 / 模拟税 / 生态路径依赖 / 基数无关复杂度是四类不同问题，讨论前先归类：
  [docs/positioning/TERNARY-BOUNDARIES.md](docs/positioning/TERNARY-BOUNDARIES.md)。
- 三进制构建工具（M0–M3 + 2026-11-08 补齐）：`.tri`/Verilog 子集 → 化简 + e-graph **饱和重写**
  （规则逐条自证，`--cost nodes|gates` 代价模型）→ **多线程**位并行真值表 →
  `TRB2` v3（含变量名）/CSV/`lookup.c`/`direct.c`（`--backend direct|both` 直算，交换律 CSE + DCE）/双导轨 Verilog/WGSL 查表内核；
  默认只写规范产物（`expr.txt` + `truth.tritbin` + `build.json`），`--full` 写 CSV/lookup/direct/design.v；
  `trit-build <src> [--out DIR] [--full|--compact] [--check] [--decode BLOB] [--no-cache] [--cache stats|gc|prune|top] [--cache-keep N] [--cache-max-bytes BYTES] [--cache-top N] [--cache-prune-after] [--emit-verilog] [--verify-hdl] [--emit-gpu] [--backend table|direct|both] [--verify-c] [--threads N]`；
  交互调试时可用 `TRIT_HDL_SAMPLE=N` 让 `--verify-hdl` 只抽约 N 行跑 iverilog（末行总会补检），不设置仍全量；
  为什么只做这一层、哪部分仍靠 LLVM/Rust 见 [docs/reference/TERNARY-TOOLCHAIN.md](docs/reference/TERNARY-TOOLCHAIN.md)。
- 三进制训练实验（`trit-train`）：三值 STE（Identity/Clipped/Soft）+ 每行 scale、
  位平面 ALU（Kleene/Łukasiewicz/Bochvar）+ 并发/预取剖析。边界与读数见
  [crates/trit-train/README.md](crates/trit-train/README.md)。
- 编辑器支持（M0）：`trit-lsp` 是 `.tri` 的语言服务器（诊断 / 悬停真值表 / 补全 / 文档符号），
  语义直接复用 `trit-core` / `trit-eval`，不另写解析器。见
  [crates/trit-lsp/README.md](crates/trit-lsp/README.md)。
- 只做**真值函数**三值逻辑；硬件四态 `0/1/X/Z` 与 X-optimism 不在范围内。
- 不做时序模型检验、通用 SMT、通用硬件仿真；导出的组合子集用 iverilog 自检（`--verify-hdl`）。
- 穷举参考是逐赋值的，18 变量约 12.6 s，仅用于小规模对拍。

## 开发

```bash
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace
# 存储优先构建（无增量、无本仓 debug；CI/产物测量用）
cargo build --profile lean -p trit-build
```

发布二进制不要嵌构建机路径（Rust std 的 panic 路径会带 `$HOME`，含用户名）：
`RUSTFLAGS="--remap-path-prefix=$HOME=~" cargo build --release`。Release 工作流已自动加这一步；
`trit-redteam binary` 会把这些路径标成 `rust-toolchain`（而非我们的问题）。

CI 另外覆盖：`docs`（rustdoc `-D warnings`）、`action`（用 `examples/policy.json` 跑复合 Action 自测）、
`MSRV`（1.101，`--locked`）、`wasm`（wasm32 构建）与 `package`（每个 crate 可打包）。
Release 前会校验 tag 与 `trit-cli` 版本一致。

`main` 使用线性历史；贡献流程与本地检查见 [CONTRIBUTING.md](CONTRIBUTING.md)。
治理模型为 **BDFL**：架构变更、发布与关键路径审查由维护者最终拍板，详见 [GOVERNANCE.md](GOVERNANCE.md)
与 `.github/CODEOWNERS`。

## 许可

双许可：[MIT](LICENSE-MIT) 或 [Apache-2.0](LICENSE-APACHE)。
