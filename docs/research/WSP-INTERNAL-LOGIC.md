# WSP 内部逻辑读取：从「特征」到「程序」

> 状态：**M0 已跑通**，代码在 `benchmarks/wsp-internal-logic/README.md`，读数见
> [WSP-INTERNAL-LOGIC-RESULTS.md](WSP-INTERNAL-LOGIC-RESULTS.md)。
> M1（更多算法泛化）已由 10 个程序覆盖；M3（循环结构上的真串行）已有最小切片
> （`compile_cell` + `recurrent`，与展开式前馈逐串等价）；M2（网表级等价）**不可直接落地**：
> `trit-circuit` 的 AIGER 只认组合逻辑、明确拒绝时序，而 DFA 是时序对象——
> 这是能力缺口，不是排期问题，详见 RESULTS §13。
> 本文只写「怎么把读懂内部逻辑变成可判定问题」，不含实现；任何完成类的说法都不成立。
> 论文分两类标注：**已核**＝取过 arXiv abs 页核对标题/摘要/会议；**仅标题**＝只在 arXiv
> 检索页看到标题与摘要，未取 abs 页。
>
> **2026-12-08 Lean 锚点**：`lean/TritFormal/WSPLogic.lean` 已对 `at_least_two_ones`
> 在声明域（长度 ≤ 3 的 15 个串）给出 L-C / L-D 的第一个可复算锚点：网络输出 = 三状态
> 显式 DFA 的判决，层 1/层 2 的前激活 = 显式整数轨迹。它只覆盖小夹具/有限域，
> 不改变本文“没有通用实现/提取算法”的边界；同时更正 benchmark 的 `states_ref=7`
> 不是标准 DFA 最小性（三状态见证已入 Lean），并证明三状态下层 1 前激活决定 DFA 状态
> （`hidden_to_state_conflicts=4` 只是 7 状态前缀树的伪影）。
> L-D 的干预也已进 Lean：替换层 1 的 9 个 hidden 单元（三值）后，尾部前激活等于显式
> `programPre`；并有一个具体承重单元见证、一个“15 串只有 8 类 hidden”的非单射负结果。
> 第二案例 `WSPLogicXor` 用 `WSP.lean` 的 `xorNet`（2-bit parity）复现同一套
> hidden→state→干预（2 hidden / 2 状态 / 2 单元 × 三值）；它是独立夹具，不是 benchmark
> 的编译 parity 网络。
> 第三组 `WSPLogicCompile` 把 `benchmarks/wsp-internal-logic/src/compile.rs::compile`
> 照进 Lean，直接求值 benchmark 自己的 `parity` / `mod3` 程序（`max_len=3`）：
> L-C、逐层状态轨迹、改状态位的承重见证都已证；本组只固定 `max_len=3`。
> 后续 `WSPLogicCompileAny` 已把同一 `compile` 展开式推广到任意良构 DFA / 任意
> `max_len`：层表拆成 `init :: 每步 [AND, OR] ++ out`，四类层保持
> `compileLane`，整网输出 = `[d.run (w.take maxLen)]`，并给出 L-C 存在程序与
> L-D 的前缀可读/后缀可干预桥；长度边界负结果 `compile_ignores_suffix` 另登记。
> 反方向由 `WSPLogicCompileExtract` 补：只读 init / OR / out 三层权重，
> `readDfa_compile` / `extractDfa_compile` 读回源 DFA 的归一化版本（缺失 `delta`
> 补 `step3 q 0/1`），`extractDfa_wf` / `extractDfa_run_eq` 给良构与任意二值串
> `run` 等价；`k` 由 `d.accept.length` 传入，`maxLen=0` 实际 `Net` 无 OR 层，
> `extractDfa d 0` 读的是分解出的 `compileOr` 子层，不能读非自环转移。
> 但仍无 Rust 权重级 refinement，也不是任意长度 DFA。
> 第四组 `WSPLogicCell` 补另一条执行路径：`compile_cell` 的单步 cell 与
> `recurrent::run` 的同一组权重复用，3 步串行轨迹/接受都已证，且 3 步轨迹已与
> 展开式 `compile` 同步；另证任意合法 3 符号序列的任意长度 cell 轨迹 =
> DFA 状态序列（`runCellVals_eq` / `*Cell_run_any`）。
> 第五组 `WSPLogicCellWords` 把实际 `encode3` 串拆成 `symbolsOf` + `symBits`，
> 证 `parity` / `mod3` 的 `runCellTrace` 对任意 `w`、任意 `n` = `stepVals` 的
> DFA 状态 one-hot（`*Cell_trace_any`）。实际编码串这一侧的任意长度桥已证。
> 第六组 `WSPLogicCellAccept` 再把接受接到最后状态：任意三值输入（含 `Unknown`）、
> 任意 `n+1` 步的 `runCellAccept` = 显式 DFA 在 `w.take (n+1)` 上的 `run`
>（两 DFA 的 `False` 分支恰好自环，所以 `Unknown` 与 End 落在同一转移）。
> 第七组 `WSPLogicCellAny` 把 `compile_cell` 的单步正确性推广到**任意 DFA**：
> `cell_step_any` 对任意 `d`、`q < accept.length`、`a < 3` 证 `Net.forward (compileCell d)`
> 的 cell 输出 = `d.step3 q a` 的 one-hot；`cellL1_sum` / `cellL2_sum` 已 choice-free。
> `runCellSymbols_any` / `runCellTrace_any` 进一步在状态数非空 + 状态闭合前提下，
> 给任意合法 `Fin 3` 序列 / 实际 `encode3` 串的任意长度轨迹；初始状态固定为 0，
> 闭合前提不可省。`runCellAccept_any` 把 `runCellAccept d w (n+1)` 接到
> `d.run (w.take (n+1))`，另需 `d.start = 0` 与 `hstep`；`runCellAccept_any_binary`
> 在 `w` 只含 `True`/`False` 时完全去掉 `hstep`，对 `d.start = 0` 的 DFA 二值输入
> 直接成立；`runCellAccept_any_selfFalse` 把 `hstep`
> 换成 `delta[q][0] = q`，覆盖 parity/mod3 与所有 `False` 分支自环的 DFA（含 `Unknown`），
> 同样需 `d.start = 0`。
> 状态闭合已从假设抬成 `Dfa.WF`（`start` 界内 + 每个状态两个 `delta` 目标界内）：
> `Dfa.step3_lt_of_wf` 直接给出任意 `Fin 3` 的 `step3` 仍界内，`parityDfa_wf` /
> `mod3Dfa_wf` 证明两个既有夹具确实良构；良构版
> `runCellAccept_any_binary_wf`（二值输入，无需 `hstep`）、
> `runCellAccept_any_selfFalse_wf`（`delta[q][0] = q`，覆盖 `Unknown`）与
> `runCellAccept_any_wf`（需显式 `hstep`）已消掉 `hstart`/`hcl`，但仍需
> `d.start = 0`。起点归一化版 `runCellAccept_any_binary_wf_normalized` /
> `runCellAccept_any_wf_normalized` / `runCellAccept_any_selfFalse_wf_normalized`
> 把目标改成 `{ d with start := 0 }.run (w.take (n+1))`，任意良构 `d` 不再需要
> 原 `d.start = 0`；`Dfa.wf_setStart0` 保证改起点后仍良构。
> `Dfa.WF` 的来源也接到 `dfa.rs::from_accepts` 的前缀树模型：
> `prefixDfa` / `fromAccepts` 用 `pre`、`dead`、`pre.map accepts ++ [false]` 复刻构造，
> `prefixDfa_delta_bound` 给子前缀下标与 `dead` 的界，`fromAccepts_wf` 证明
> `fromAccepts len accepts` 必满足 `Dfa.WF`（choice-free；模型级，不是 Rust 源码 refinement）。
> 三者都覆盖 `n+1` 步（至少 1 步）；0 步已由 `runCellAccept_zero` /
> `runCellAccept_zero_eq_run`（`Dfa.WF` + `d.start = 0`）桥到 `d.run (w.take 0)`，
> 对齐 Rust `initial_state(k)` 固定状态 0；`runCellAccept_zero_normalized` 对任意
> 状态数非空的 `d` 改接 `{ d with start := 0 }.run`。`runCellTrace` 现在也固定从状态 0
> 起步；接受桥额外带 `d.start = 0`，因为显式 `Dfa.run` 从 `d.start` 起步。
> 轨迹结构另有 L-D 锚点：`stepVals_append` / `runCellSymbols_append` 把状态序列/轨迹
> 按前缀切开，后缀从前缀末状态继续；`runCellSymbols_intervene` 证中间状态可干预：
> 重置为任意 `q` 的 one-hot 后，前缀不变、后缀 = 从 `q` 出发的 DFA 状态序列。
> 轨迹长度与编码也已核对：`runCellTrace_length` = `maxLen`，
> `runCellSymbols_length` / `stepVals_length` / `runCellVals_length` = 符号数，
> `stateBits_inj` 证界内不同状态的 one-hot 不会相同。
> 三值一般 DFA 的 `False` 非自环
> 情形有单步负结果 `nonSelfFalseDfa_unknown_ne` 与任意 `n > 0` 的整串族
> `nonSelfFalseDfa_unknown_run_ne`（3 步 `nonSelfFalseDfa_unknown_run3_ne` 是特例）。
> 另有 `WSPLogicCompileReadout` 的逐行读数与支撑集计数工具
> （`Layer.act_getD` / `preAct_mkLayer` / `sum_range_support`），
> 以及 `WSPLogicCell` 的 4 步固定桥和 `WSPLogicCellAny` 的任意 DFA 单步/轨迹/接受桥；
> 任意 DFA 的**无条件**任意长度轨迹/接受、任意长度的 cell ↔ 展开式等价仍未证；
> 展开式 `compile` 自身的任意良构 DFA / 任意 `max_len` L-C/L-D 已由
> `WSPLogicCompileAny` 在模型层证出，但仍不是 Rust refinement。

> **2026-12-18 #11 加法实验**：三位数十进制加法的最小隐性推理实验已跑通（`--addition`，见 §16）
> **2026-12-18 #11 Lean 锚点**：`lean/TritFormal/WSPLogicAddition.lean` 已补模型级锚点（`addition_net_eq_ref` / `addition_carries_eq_ref` / `addition_forced_eq_ref` / `forced_carry_changes_output`），覆盖阈值行、门行与逐列进位语义；不逐位复刻 21,614 个权重。
> （`benchmarks/wsp-internal-logic` 的 `--addition`）：`D_out` 1,000,000 对 `diff=0`；
> `D_carry` 4096 对隐藏进位读数 `read_diff=0`、24,576 次强制进位干预
> `intervention_diff=0`；并用 `repair` 暴露“行为修复可绕过隐藏进位机制”的负结果。
> 读数与边界见 [WSP-INTERNAL-LOGIC-RESULTS.md](WSP-INTERNAL-LOGIC-RESULTS.md) §16。
> 这是 Rust 穷举实验，尚无 Lean 锚点，也不改变 M0 的模型层边界。

## 0. 一句话

把「读懂权重」从**特征层**（这个方向对应什么概念）提到**程序层**（这段权重等价于什么
算法），并让「等价」在 trit 的有界域上成为**可判定**而不是近似：反编译出最小自动机、
穷尽验证中间状态承重、把状态轨迹读成思考链。

## 0.5 现有资产（不要从零写）

`crates/trit-wspace` 已经有行为级与零件级的读取，缺的是**逻辑级**：

<!-- claims-ok 状态列按 docs/positioning/STATUS.md 的口径写「已跑通」，逐项复算见 `benchmarks/wsp-internal-logic/README.md` -->
| 能力 | 现状 | 属于哪层 |
|---|---|---|
| `Oracle` 穷举行为（`crates/trit-wspace/src/oracle.rs`，上限 2^20 / 3^10） | 已跑通 | 行为 |
| `Oracle::exact` 逐样本判等（同文件） | 已跑通 | 行为 |
| `probe` 行级消融 / `localize` 行内 trit 定位 | 已跑通 | 零件 |
| `explain` 单样本为什么错 / `analyze` 单点编辑实测影响 | 已跑通 | 零件 |
| `repair` 无梯度精确修补 | 已跑通 | 搜索 |
| `program` / `Patch` / `Journal` 前置后置行为条件与回滚 | 已跑通 | 事务 |
| **中间状态轨迹** | **缺**：`grep trace crates/trit-wspace/src` 零命中 | — |
| **状态抽象 / 最小化** | **缺** | — |
| **权重 → 程序 反编译** | **缺** | — |
<!-- claims-end -->

可复用的外围件：

- `crates/trit-wspace/src/net.rs` 的 `forward` 只返回最终输出；`pre_activations`
  返回每层整数前激活，已经够当「状态向量」的原材料。
- `crates/trit-machines/src/vm.rs` 的三值栈式解释器遇到 `X` 会**分叉**并返回所有可能输出与
  路径数——它本身就是一个「思考链可读」的执行器，可作为轨迹层的参考语义。
- `crates/trit-circuit` 有 AIGER/BLIF 网表、SAT-CNF、技术映射：逻辑级路线要借它的
  「网表 ↔ 逻辑等价」工具，而不是另造一套。

## 1. 问题定义：什么叫「读懂逻辑」

四层，每层给**可机器判**的判据，不给「看起来像」：

| 层 | 回答什么 | 判据 | 本仓现状 |
|---|---|---|---|
| L-A 特征 | 某方向/单元对应什么概念 | 探针/消融的相关性，只能给「相关」 | `probe`/`localize` |
| L-B 电路 | 哪些单元经什么路径产生行为 | 消融后行为漂移是否显著 | `probe` 的粗版 |
| L-C 逻辑 | 这段权重等价于什么**程序** | 存在 P 使穷举域上逐点相等 | 展开式 `compile` 的任意良构 DFA / 任意 `max_len` **已证**（`WSPLogicCompileAny`，模型层）；一般三值前馈网仍**通用缺**；另有 `at_least_two_ones`、2-bit XOR、`compile(parity,3)` / `compile(mod3,3)` 固定锚点 |
| L-D 轨迹 | 这次计算的中间状态序列是什么 | 每步可干预、可承重 | 展开式 `compile` 的前缀可读/后缀重置已证（`compile_steps_lane_read` / `compile_suffix_forward`）；一般网络与 `compile_cell` 的无条件任意长度仍**通用缺**；`at_least_two_ones` 9 单元、2-bit XOR 2 单元与编译状态位干预已入 Lean |

本文说的「读懂」指 **L-C + L-D**，形式化为两条同时成立：

1. **行为等价**：存在显式程序 `P`（自动机 / 结构化程序），使得对声明域 `D` 的每个输入
   `x`，`Net(x) = P(x)`。`D` 必须写在报告里，域外一概不主张。
2. **状态承重**：存在把网络中间激活映到 `P` 的中间变量的映射 `φ`，且对所有**穷尽的**
   interchange intervention 都成立——把某一步的激活换成另一条输入的，输出必须按 `P` 的
   语义变化；不变化的那一步是装饰。

只有第 1 条，得到的是一份**描述**（可以拟合但没解释力）；加上第 2 条才是**机制**。

「读懂思考链」在这一框架下不是读输出文本的 CoT（已有多篇证伪，见 §2 第四组），而是：

- 轨迹 = 网络一次前向的离散中间状态序列；
- **可读** = 轨迹能映射到 `P` 的变量命名（「当前进位=1」「已见左括号=2」）；
- **忠实** = 沿轨迹做单步干预，输出按 `P` 预测改变（不是「换个说法照样对」）。

## 2. 论文地图（四组）

### 2.1 程序 ↔ 权重（双向）

| 论文 | 结论 / 对本文的用处 | 核实 |
|---|---|---|
| Tracr: Compiled Transformers as a Laboratory for Interpretability, arXiv:2301.05062 | 把人类可读程序编译成 transformer 权重；真正价值是**提供 ground truth**，让「读对了没有」第一次有答案。本文路线 3 反向用它。 | 已核（NeurIPS 2023 Spotlight） |
| Transformers Learn Shortcuts to Automata, arXiv:2210.10749 | 浅层 transformer 能表示任意有限状态自动机（层级重参数化）。含义：**层数 ≠ 推理步数**，所以轨迹不能按层读。 | 已核 |
| Weight-Space Programming Doesn't Need Transformers（本仓已复现过读取器） | 无梯度时 LLM 倾向把事实编译成稀疏表 + 固定读取器。含义：**任务是查表就没有算法可读**；要读逻辑必须先要求任务是算法。 | 本仓已有复现记录 |

### 2.2 从网络提取自动机 / 程序（L-C 的主力工具）

| 论文 | 结论 / 对本文的用处 | 核实 |
|---|---|---|
| Extracting Automata from RNNs Using Queries and Counterexamples, arXiv:1711.09576 | L* 主动学习提 DFA，网络当 oracle。本文不需要 L*：`Oracle` 能穷举完整行为表，可直接构造。 | 已核（ICML 2018） |
| Extracting Finite Automata from RNNs Using State Merging | 状态归并范式；反直觉读数：**训练超过收敛点会让内部状态空间压缩**，提取更容易。 | 仅标题（2022-01） |
| Weighted Automata Extraction and Explanation of RNNs for NL Tasks | 加权自动机；处理转移稀疏与上下文丢失。 | 仅标题（2023-06） |
| Extracting Weighted Finite Automata from RNNs for Natural Languages | 同上，ICFEM 2022 版。 | 仅标题 |
| Synthesizing Context-free Grammars from RNNs | 把 DFA 序列升成 CFG，比正则更强。 | 仅标题（TACAS 2021） |
| A Formal Language Approach to Explaining RNNs（LEXR） | 用 LTL 描述时序性质，比 DFA 更接近人类语言；PAC 保证。 | 仅标题（2020） |
| Learning Deterministic Weighted Automata with Queries and Counterexamples | 噪声下的 L* 变体，抽 PDFA。 | 仅标题（NeurIPS 2019） |
| A Comparative Study of Rule Extraction for RNNs | 提取成功率随语法复杂度下降；低复杂度语法多数网络可提。 | 仅标题（2018） |

### 2.3 因果抽象（L-D 的判据来源）

| 论文 | 结论 / 对本文的用处 | 核实 |
|---|---|---|
| Causal Abstractions of Neural Networks, arXiv:2106.02997 | 形式化「高层因果模型是低层网络的忠实简化」，interchange intervention 的定义出处。 | 已核（NeurIPS 2021） |
| Finding Alignments Between Interpretable Causal Variables and Distributed Neural Representations（DAS）, arXiv:2303.02536 | 用梯度找对齐、允许分布式表示。三值离散上下文里可换成**穷举对齐**，不需要梯度。 | 已核 |
| Towards Automated Circuit Discovery for Mechanistic Interpretability（ACDC）, arXiv:2304.14997 | 自动找电路；把手工流程系统化。本文的电路层可借它的「选度量 + 换数据集」框架。 | 已核（NeurIPS 2023 Spotlight） |

### 2.4 思考链的忠实性（为什么不能读文本 CoT）

| 论文 | 结论 / 对本文的用处 | 核实 |
|---|---|---|
| Language Models Don't Always Say What They Think, arXiv:2305.04388 | CoT 可系统性歪曲真实原因；加偏置特征后模型照样编理由，准确率最多掉 36%。 | 已核（NeurIPS 2023） |
| Measuring Faithfulness in CoT Reasoning, arXiv:2307.13702 | 干预 CoT 测忠实度；模型越大越不忠实。给出「干预」这套实验范式。 | 已核 |
| Chain of Thought Monitorability, arXiv:2507.11473 | 把可监控性当安全抓手，同时指出它脆弱。 | 已核（作者页） |
| Quantifying the Necessity of CoT through Opaque Serial Depth, arXiv:2603.09786 | **量化**「不经可读中间步最多能做多深计算」，开源算任意网络上界的方法。可直接借来证明「这条链真在算」。 | 已核 |
| Training LLMs to Reason in a Continuous Latent Space（Coconut）, arXiv:2412.06769 | 连续潜空间推理；连续 thought 可编码多条候选路径（BFS）。 | 已核（COLM 2025） |
| Unlocking the Black Box of Latent Reasoning: An Interpretability-Guided Approach to Intervention | 结构/因果/几何三探针，早期潜向量是因果枢纽；训练无关的解码期干预。 | 仅标题（ACL 2026） |
| LLM Reasoning Is Latent, Not the Chain of Thought | 立场文：研究对象应是潜状态轨迹而非表面 CoT；提出 H0/H1/H2 三假设。 | 仅标题（2026-04） |
| SPOT: Span-level Pause-of-Thought | 把 CoT 压成潜 pause token，用冻结头解码保持可读。 | 仅标题（2026-03） |
| Project Ariadne: A Structural Causal Framework for Auditing Faithfulness | 用 SCM + do-calculus 对中间推理节点做硬干预，测 Causal Sensitivity；发现「因果解耦」。 | 仅标题（2026-01） |

## 3. 为什么这条路线在三值上成立、在 f32 上不成立

| 性质 | f32 大模型 | trit 三值 + 有界域 |
|---|---|---|
| 行为等价 | 只能抽样估计 | **穷举判定**（`Oracle::exact`） |
| 反编译 | 数值噪声，不可逆 | 离散，可逆 |
| 干预 | 抽样、统计显著 | **穷尽所有干预对** |
| 状态空间 | 连续高维，无限 | 有限，可枚举、可最小化 |
| 「读懂」的性质 | 解释（可信度打分） | **证明**（对/错） |

代价同样明确：只能小网络；三值表达力有限；有界域外**不主张任何结论**。这三条要写进
每份报告的未证栏。

## 4. 四条路线（按可控性排序）

### 路线 1：权重 → 最小自动机（先做）

不用 L*，直接构造：

1. `Oracle` 穷举得到完整行为表；
2. 按 Myhill–Nerode 做**后缀等价类**划分（两个前缀等价 ⟺ 对所有后缀输出相同）；
3. 等价类即状态，得到**最小** DFA/Mealy 机；
4. 与人工写的参考自动机对拍：状态数、转移表、逐输入输出。

判据三条硬指标：`DIFF=0`；状态数等于 Myhill–Nerode 等价类数（即最小）；转移表逐项相等。

> 注意：当前 `benchmarks/wsp-internal-logic` 的 `dfa::from_accepts` 是**前缀树 + `DEAD`**，
> 不是这条路线说的 Myhill–Nerode 最小机；它报的 7 只能读作同构造前缀树的相对状态数。
> 三状态 DFA 已在 Lean 中作为反例/见证（见 RESULTS §4）。

这是「读出的是程序，不是特征」的最硬证据。

### 路线 2：中间状态的因果抽象（读思考链）

1. 把 `pre_activations` 的离散状态按行为等价折叠成少量状态；
2. 给每个状态分配高层变量名（来自参考程序）；
3. 做 interchange intervention：把样本 A 第 k 步的状态换成样本 B 的；
4. 验证输出是否按参考程序的语义变化。

三值离散 ⇒ 干预空间有限 ⇒ **可以穷尽**，给出「完全忠实」而非「抽样忠实」。这一步补的
正是 §2.4 那组论文指出的洞：不读模型说的话，读它的内部状态，并证明这个状态承重。

### 路线 3：Tracr 反向闭环（唯一能证明方法有效的实验）

`program → 三值权重 → 反编译 → 必须逐位恢复原程序`。

Tracr 用 f32，编译带数值噪声，只能评估「准确率」。三值上是精确的，所以这里可以要求
**恢复率 100%**，否则就是负结果入册。这是本文最值得先做的校准实验：没有 ground truth，
「读懂了」无法证伪。

### 路线 4：真串行 —— 轨迹即链

单次前向深度固定，不随问题变长，所以严格意义的「思考链」需要循环结构：

- 用 `crates/trit-machines` 的三值 VM（`X` 分叉）当执行器，轨迹天然是状态序列；
- 或用 looped/recurrent 结构把多步推理展开；
- 用 opaque serial depth（arXiv:2603.09786）的方法给「不经过可读步最多能算多深」算上界，
  作为「这条链不是装饰」的量化证据。

## 5. 最小切片（M0）

对象：一个**已知算法**的三值网络（三选一，按实现成本排序）：

1. 3-bit 二进制加法器（有进位，状态少，参考程序最短）；
2. 括号匹配 DFA（状态 3–4 个，轨迹直观）；
3. Tomita #3（`2.2` 那组论文的标准基准，可对外比较）。

步骤：

| 步 | 内容 | 产出 |
|---|---|---|
| M0a | 用 `Oracle` 穷举行为表 | 完整输入→输出表 + 域声明 |
| M0b | Myhill–Nerode 最小化 | 最小 DFA（状态/转移表） |
| M0c | 与参考程序对拍 | 状态数、转移表、逐输入三方差分 |
| M0d | 轨迹提取 + 状态命名 | 每个输入的状态序列 + 变量标签 |
| M0e | 穷尽干预 | 承重矩阵（哪步换了会变、哪步不会） |
| M0f | Tracr 反向闭环 | 程序→权重→程序 的恢复率 |

M0 不碰：大网络、f32、连续潜空间、自然语言任务。

## 6. 验收（机器可判）

- **等价**：M0c 的三方差分全零，`DIFF=0`；
- **最小**：状态数 = Myhill–Nerode 等价类数，且不存在更少状态的等价机；
  当前 M0 的 `from_accepts` 是前缀树+DEAD，**未满足这一条**；三状态 DFA 只是“存在更少状态机”的
  见证，不是通用最小化算法的实现。
- **承重**：M0e 的干预预测一致率 100%（有一步不一致就说明 `φ` 选错了，重选而不是放宽判据）；
- **闭环**：M0f 恢复率 100%；低于 100% 时按失败处理并写清哪一类程序恢复不了；
- **可复算**：一条命令跑完，读数写进 `docs/research/WSP-INTERNAL-LOGIC-RESULTS.md`；
- **负结果入册**：状态爆炸 / 提取不出 / 不等价，全部记录，不许只报成功的例子。


## 6.5 已验证（M0）

| 判据 | 读数 | 出处 |
|---|---|---|
| 提取 DFA 与网络逐串相等 | 10 个程序、`max_len` 1–14，`DIFF=0` | RESULTS §10 |
| 状态数最小 | **当前 M0 不满足**：`from_accepts` 是前缀树+DEAD，报的是构造相对状态数；三状态见证已入 Lean | RESULTS §4 |
| 轨迹层信息瓶颈 | `hidden→out` 冲突 0 | RESULTS §8 |
| 承重 | 手写网络 9/9；编译网络 OR 层逐层非零 | RESULTS §9 |
| Tracr 闭环 | 10 程序 × 4 档域逐项相等 | RESULTS §10.4 |
| End 冻结 | 自环性质测试 | RESULTS §10.4 |
| 预算 | `states = 2·max_len + 1`，1–14 位 | RESULTS §11 |
| 规模 | 20 状态 / 9 源未撞上限 | RESULTS §10.5 |

未覆盖：M1–M3；编译网络「每个状态位分别承重多少」只有非零断言。

## 7. 交付物

- 本文（设计）。
- `docs/research/WSP-INTERNAL-LOGIC-RESULTS.md`（读数 + 未证栏）。
- `benchmarks/wsp-internal-logic/`（独立 workspace，不进 CI）：Rust 实现最小化 + 轨迹 + 干预；
  Python 只作对齐基线，不交付。
- 若路线 1 成立，再考虑把状态最小化收进 `crates/trit-wspace`（`state` 模块），并补
  `WSP1` 工件里的状态表导出。

## 8. 禁区

- 不在 f32 大模型上宣称「证明了逻辑」——那里只能抽样。
- 不把「最小 DFA」直接当「人类可读」：唯一 ≠ 好懂，命名/结构化是独立问题（见 §11）。
- 不用「看起来像某个算法」当结论；没有 `DIFF=0` 就只是假设。
- 不在有界域外主张任何等价性。
- 不把 Python 训练产物当交付。

## 9. 失败回退

- 状态爆炸（等价类数超预算）：缩域或缩网络，记录「该规模下不可读」，不换成近似方法硬凑。
- 干预一致率达不到 100%：说明状态折叠太粗（把不同变量合并了），先细化再测；仍不行则
  报告「该网络不存在小状态抽象」，这本身是负结果。
- Tracr 反向恢复失败：定位是哪类结构恢复不了（查表 / 算术 / 分支），写进未证栏。

## 10. 里程碑

| 阶段 | 内容 | 验收 |
|---|---|---|
| M0a–M0c | 穷举 + 最小化 + 对拍 | 三方差分全零 |
| M0d–M0e | 轨迹 + 穷尽干预 | 承重矩阵 + 一致率 100% |
| M0f | Tracr 反向 | 恢复率读数（100% 或失败类别） |
| M1 | 换算法（加法 → 括号 → Tomita） | 同一套判据，看提取率随复杂度怎么掉 |
| M2 | 接 `trit-circuit` 做逻辑等价 | 网表级等价判定 |
| M3 | 循环结构上的真串行轨迹 | 用 opaque serial depth 给上界 |

## 11. 难度与工作量

- 难度：**S**（独立 oracle / 性质测试 / 负结果入册 / 明确的域声明，四门槛齐全）。
- 预估：M0 2–3 周（单人）；M1 +1 周；M2/M3 另计。
- 与 trit 主线的关系：**中**——复用 `Oracle` 与离散语义，但产出的是「读取方法」而非新算子。

## 12. 未证栏

- 本包没有通用实现/提取算法；只有 `lean/TritFormal/WSPLogic.lean` 的
  `at_least_two_ones` 锚点、`WSPLogicXor.lean` 的 2-bit XOR 第二夹具，
  `WSPLogicCompile.lean` 的 benchmark `compile(parity,3)` / `compile(mod3,3)`，
  `WSPLogicCell.lean` 的 `compile_cell` / 3 步串行轨迹与任意合法符号序列，
  以及 `WSPLogicCellWords.lean` 的实际 `encode3` 串任意长度轨迹、
  `WSPLogicCellAccept.lean` 的任意三值输入任意步数接受、
  `WSPLogicCellAny.lean` 的任意 DFA 单步、条件版任意长度轨迹与实际接受桥
  （`runCellAccept_any` / `runCellAccept_any_binary` / `runCellAccept_any_selfFalse`，choice-free），
  以及 `Dfa.WF` / `Dfa.step3_lt_of_wf` / `parityDfa_wf` / `mod3Dfa_wf` 与良构版
  `runCellAccept_any_binary_wf` / `runCellAccept_any_selfFalse_wf` /
  `runCellAccept_any_wf`（已消掉 `hstart`/`hcl`，但需 `d.start = 0`；二值输入无需 `hstep`）；
  `Dfa.WF` 的来源另有 `prefixDfa_wf` / `fromAccepts_wf`，对 `dfa.rs::from_accepts`
  的前缀树模型（`pre` + `dead` + 末尾 `false`）证明 transfers 全界内；这是模型级，不是
  Rust 源码级 refinement。同一节另有表读数精确性：`prefixDfa_delta_getD` 展开单行转移，
  `prefixDfa_accept_getD` / `fromAccepts_accept` 证明 `accept[prefixIndex pre w] = accepts w`，
  `idxOf_lt_length_of_mem` 用 `List.findIdx_lt_length_of_exists` 避开
  `List.idxOf_lt_length_iff` 的 `Classical.choice`；这一表读数已接到整串 `run`：
  `fromAccepts_step_eq` 给单步状态，`fromAccepts_foldl_eq` 沿后缀归纳，
  `fromAccepts_run_eq` 证明声明域 `allWords maxLen` 上
  `(fromAccepts maxLen accepts).run w = accepts w`。仍是模型级，不是 Rust 源码级
  `HashMap` refinement，也不覆盖域外输入；域外负结果
  `fromAccepts_run_outside_counterexample` 给出 `maxLen=0` 的 `[True]` 落 `dead`。
  `fromAccepts_program_exists` 把这条逐点等式抬成 L-C 的存在形式：对任意接受谓词，
  存在良构显式 DFA 程序 `P`，在 `allWords maxLen` 上逐串等于该谓词。
  cell 侧对应 `cell_LC_program_exists`：对任意良构 `d`，同一个
  `P = { d with start := 0 }` 对所有 `max_len`（含 `0`）和所有二值 `w` 满足
  `runCellAccept d w m = P.run (w.take m)`。三值版另把二值输入限制放开：
  `cell_LC_program_exists_selfFalse`（`delta[q][0] = q`）与
  `cell_LC_program_exists_hstep`（显式 `hstep`）覆盖含 `Unknown` 的任意输入。
  展开式 `compile` 侧对应 `WSPLogicCompileAny`：`compile_layers_eq` 拆层表，
  `compileInit_act` / `compileAnd_act` / `compileOr_act` / `compileOut_act` 逐层保持
  `compileLane`，`compile_steps_lane` / `compile_forward_eq` / `compile_run_eq`
  给任意 `n ≤ max_len` 的前缀状态与整网输出，`compile_LC_program_exists` 对任意良构
  `d`、任意 `max_len` 给出声明域 `allWords maxLen` 上的显式程序 `P`；
  L-D 由 `compile_steps_lane_read` / `compile_suffix_lane` / `compile_suffix_forward`
  覆盖前缀可读、后缀重置与显式 `runFrom` 的承重等价。四类层的 `#print axioms`
  均为 `[propext, Quot.sound]`，无 `Classical.choice`、无 `sorry`。负结果
  `compile_ignores_suffix` 登记长度边界：`max_len ≤ w.length` 时追加后缀不改变输出。
  这些仍是 `compile` 模型层，不是 Rust `HashMap` / 权重级 refinement。
  Rust 侧另有 `scripts/wsp_compile_refine.py` 的可复算权重差分：全部 1/2 状态 DFA ×
  `max_len 1..=3`（有界穷举）加固定种子 3..8 状态随机 DFA，550 个 DFA×`max_len`、
  703818 个整数与 Lean `compile` 逐位一致；`--negative` 自测能捕获篡改，
  `--corpus` 可对任意自备 DFA 语料复跑。这不是 universal refinement，只是逐实例锚点。另一个负结果是 `compile_zero_init_cols`：
  Lean 在 `max_len=0` 仍构造 0 列层，Rust `Layer::new` 拒绝零列并返回 `Err`，
  所以 Rust 侧检查从 `max_len=1` 起。
  读回方向已补模型层：`WSPLogicCompileExtract` 的 `readStart` / `readAccept` /
  `readTarget` / `readDfa` 只读 `compileInit` / `compileOr` / `compileOut` 权重，
  `readDfa_compile` / `extractDfa_compile` 证明读回 = 源 `d` 的归一化版本
  （`{ d with delta := normalizedDelta d }`，缺失项补 `step3 q 0/1`），
  `readDfa_wf` / `extractDfa_wf` 与 `readDfa_run_eq` / `extractDfa_run_eq` 给良构和
  任意二值串 `run` 等价。口径限制：`k` 由 `d.accept.length` 传入，不由层表形状反推；
  `maxLen=0` 实际 `Net` 没有 OR 层，`extractDfa d 0` 读的是分解出的 `compileOr`
  子层，不能读非自环转移；`extractDfa_*` 的 `#print axioms` 含
  `Classical.choice`（不是 choice-free）。这不是 Rust 权重级读回，也没有对应的
  `compile_dump` 读回差分；`scripts/wsp_compile_refine.py` 仍只比对编译输出。
  编辑方向另补了 `WSPPatchDsl`：`nop` / `write` / `diffTo` / `seq` 四种逐点规则，
  `apply_eq_applyAux_patch` 把规则语义接到 `WSPPatchTx` 事务，`apply_write_same` /
  `apply_write_get?_ne` 给同值保持与单坐标 frame，`apply_diffTo` 给等长时的精确到达；
  只覆盖 `SetTrit`，不含 Rust 的 tile 级 / scale 编辑；逐点 DSL 没有对应的 Rust
  解析器。结构级另有 `WSPGaugeRow` / `WSPGaugeNeg` / `WSPGaugeDsl`：
  `swapTwoAt i` 把第 `i`/`i+1` 个单元换位，`preAct_swapTwoAt` 与
  `forward_swap_units_row_at` 证明单层和任意前缀/后缀的两层前向不变；
  `GaugeRule.forward_eq` 在 `Safe` 前提下证明任意输入前向不变，
  `apply_swap_swap` / `apply_swap_swap_row` 证明前两个或任意第 `row` 个位置
  连换两次回到原网；`swapTwoAt_swapTwoAt`、`Layer.swapRowsAtAdj_involutive`、
  `Layer.swapColsAtAdj_involutive`、`swapAdjacentRowAt_prefix_involutive` 给
  列表/单层/层表的对合；`setScale` 由 `forwardLayers_setScaleAt` 给三值前向恒等，
  `setScaleAt_setScaleAt` / `apply_setScale_setScale` 证明后写覆盖先写，
  `apply_seq_assoc` 证明 `seq` 的结合律。`WSPGaugeNeg` 另补整行取反：
  `preAct_negateRow` / `Layer.act_negateRowAt` / `Layer.act_negateColAt` 证明
  单行取反与下一层整列取反的逐层语义，`forward_negate_units_at` 给任意前缀/后缀
  的前向不变；`GaugeRule.negateRow` 的 `Safe` 要求目标层有下一层，因此只作用于
  非末层；`Layer.negateRowAt_involutive` / `Layer.negateColAt_involutive` /
  `negateRowAt_prefix_involutive` / `apply_negate_negate` 另给取反两次回到原层 /
  原网的对合律。仍只覆盖相邻 `i`/`i+1` 对，不是任意 `i`/`j` 对；Lean 侧
  `Safe` 对 `setScale` 要求 `0 < value`，与 Rust 的正 scale 约束对齐（`Rat` 的
  有限性自动，但 Rust `f32` 还拒绝非有限值）。Rust 侧已补
  `crates/trit-wspace/src/gauge.rs`：`GaugeRule::parse` 支持 `nop` /
  `swap-adjacent` / `swap-adjacent-row` / `negate-row` / `set-scale` 五种原子
  规则，以及二元复合 `seq (r1) (r2)`；复合规则先对克隆网执行前半段，再计算
  后半段并合并编辑，仍由单个 `Patch` 事务提交。`check` / `apply` 先拼 `Patch`
  再走事务校验；列侧改写用现有 `SetTile` 表达，不新增列级 `Edit`。
  `tests/gauge_rule.rs` 在 XOR 与三层网上穷举三值输入，覆盖前向不变、
  取反/换位两次回原网、`seq` 与连续应用等价、越界/末层拒绝与事务失败不改网络。
  另有 `gauge::normalize`：先把所有层 scale 统一为 1，再对隐藏层逐行翻正首个
  非零符号，并用 `swap-adjacent-row` 按 `(权重, 偏置)` 字典序排序，折叠成一条
  `seq` 事务；固定三层网和 32 个随机小网测试前向不变、幂等与单条 gauge 规则
  不变性，残差层拒绝。但重复隐藏行（seed 20）和全零隐藏行（seed 25）会让精确
  的 `normalize(g(n)) = normalize(n)` 失败。`gauge::canonicalize` 改为对每个
  隐藏层的全部“行置换 × 行取反”轨道做有界枚举，按序列化键取字典序最小元；它
  在固定网、16 个随机网和 seed 20 / 25 上通过精确不变性。候选从不整层物化：
  置换按字典序滚动、掩码按二进制递增，用游标枚举；过滤阶段只记候选编号，展开
  阶段再用 factoradic 反排名按编号复原（`signed_permutation_at`），两条路径的
  顺序由 `signed_permutation_enumeration_matches_index_order` 对拍到 `rows ≤ 4`
  全枚举。预算按**单层候选数**计：`MAX_LAYER_CANDIDATES = 12_000_000`，覆盖
  `6 行 + 3 行` 隐藏层中最大的 `46_080`、`7 行单隐层` 的 `645_120`，也覆盖
  `8 行单层` 的 `10_321_920`；9 行单层的 `185_794_560` 会被拒绝。全轨道总候选数
  是各层候选数的乘积，可以远超这个值，例如 `7 + 3` 隐藏层为 `30_965_760`、
  `7 + 6` 隐藏层为 `29_727_129_600`、`7 + 7` 隐藏层为 `416_179_814_400`；
  真正限制搜索的是节点预算与扫描预算。
  `canonicalize_with_rules` 返回同一规范网，并把 `normalize_rule` 与逐层有符号
  置换折叠成一条可重放的 `seq` 规则；固定网、8 个随机网、7 行单隐层、7+3、7+6
  和 7+7 隐藏层网测试确认 `rule.apply(原网)` 逐位等于规范网。搜索按层构造规范键，
  三层精确过滤叠在一起：**每层**先只保留达到本层最小层键的候选（全局键以逐层键
  为前缀，层键更大的候选不可能成为全局最小元），实现上按当前游标里的首行行号与
  首行取反位查一张 `rows × 2` 的表做预筛、再只给存活者算完整层键；同层候选数达
  `1024` 时按变换后的网络键合并重复子树；前缀相等时再用当前层最小层键作可采纳
  下界。三者都不改变最小元。
  返回的 `Canonicalization` 带 `candidates` / `expanded` / `visited` / `pruned` /
  `deduped` / `bounded` / `filtered` / `scanned` 计数，其中 `filtered` 是各层被
  最小层键过滤掉的候选数之和、`scanned` 是各层过滤实际比较过的候选数之和（都按
  “节点 × 候选”计，不是去重后的网络数）。内部全枚举 oracle 在
  16 个 `[3,3,3,2]` 随机网上对拍，另用 `[3,4,4,2]` 的 `147_456` 个叶候选做双隐层
  oracle；5 行、6 行、7 行单隐层、7+3、7+6、7+7、8 行单隐层网都走生产路径，候选数
  分别为 `184_320` / `2_211_840` / `645_120` / `30_965_760` / `29_727_129_600` /
  `416_179_814_400` / `10_321_920`。另有 `MAX_SEARCH_NODES = 500_000` 的独立节点
  预算，以及 `MAX_SCAN_WORK = 64_000_000` 的扫描预算（8 行单层约 `10_321_920`，
  8+8 约 `3 × 10_321_920`，留约两倍余量），超限都报错而不退回启发式。8 个
  `[3,6,3,2]` 随机种子现在为
  `filtered = 46_125..=46_217`、`expanded = 3..=8`、`visited = 1..=3`、约
  `15..=22` 毫秒（根层过滤一版是 `expanded = 50..=149`、约 `80` 毫秒，最初是
  `73_729..=140_017`、约 `0.58..=0.80` 秒）；8 个 `[3,7,2]` 随机种子为
  `filtered = 645_116..=645_119`、`expanded = 2..=5`、`visited = 1..=4`、release
  约 `17..=37` 毫秒（整层物化一版 release `24..=48` 毫秒、debug `0.22..=0.36`
  秒）；`[3,7,3,2]` seed 0 为 `filtered = 645_210`、`expanded = 7`、`visited = 2`、
  release 约 `11` 毫秒，`[3,7,6,2]` seed 0 为 `filtered = 829_428`、
  `expanded = 13`、`visited = 4`、release 约 `15` 毫秒，`[3,7,7,2]` seed 0 为
  `filtered = 3_225_592`、`expanded = 9`、`visited = 2`、release 约 `59` 毫秒
  （整层物化一版 debug 约 `0.91` 秒）。`[3,8,2]` 的 4 个随机种子为
  `scanned = 10_321_920`、`filtered = 10_321_918..=10_321_919`、`expanded = 2..=3`、
  `visited = 1..=2`、release 约 `167..=328` 毫秒、debug 约 `1.9..=5.2` 秒。
  作为对照，只做根层过滤时 7+3 / 7+6 分别是 `expanded = 101` / `184_325`，7+7
  会在 `500_001` 节点、约 `8.7` 秒后报节点预算。
  候选数达到 `1024` 的层另做兄弟状态去重：变换后取包含每层全部字段的网络键，
  键相同即网络逐位相同，只保留第一条路径；启用与否按过滤前的层内候选数判断，
  避免精确过滤把分支数降到阈值以下后失去合并。这不是近似。5 行重复行网已与
  全枚举 oracle 对拍逐位一致，并同时触发层内过滤和兄弟去重。前缀相等时的层内
  下界只对候选数不超过 `1024` 的层计算，避免大层平方级扫描。
  退化 6 行网另测：六个隐藏行完全相同（非零）时 `filtered = 45_990`、
  `expanded = 181`、`visited = 90`、`deduped = 630`、`bounded = 75`，约
  `56` 毫秒；六个隐藏行全为零时全轨道层键相同、`filtered = 0`，去重把根层
  `46_080` 个分支折叠成 1 条，最终 `expanded = 50`、`visited = 48`、
  `deduped = 46_079`，约 `0.47` 秒完成；第一隐藏层全零、出边 6 列互不相同时
  `filtered = 2_538`，层内下界把 `expanded` 压到 `46_135`、`visited = 54`、
  `bounded = 46_026`，约 `2.55` 秒完成，仍不退回启发式。全零类网是过滤的天花板：
  层键全相同，只能靠去重和节点预算。
  跨父节点复用层筛结果已被反例否掉：父节点的行置换会在子层上诱导列置换
  （`swap-adjacent-row k r` 同时换第 `k+1` 层的第 `r`/`r+1` 列），而 kept 是层键
  取最小后的候选编号集合，层键是行主序位置序列，列序一变比较顺序就变。对 4×3
  双隐层网整体左右翻转第 1 层，6 个随机种子的 kept 集合全部改变
  （`column_permutation_changes_kept_set`）。所以每层每节点扫一遍不是重复劳动；
  唯一成立的缓存键是层内容的纯函数，而不同父节点的层内容通常不同，非退化网命中率
  接近零。自同构剪枝同样没做。9 行及更大的单层（`185_794_560`）仍被单层上限拒绝；
  退化网（所有隐藏行完全相同）仍要为每个候选构造一次变换后的网络键才能发现重复。
  8 行退化网已实测（`measure_degenerate_eight_hidden_rows`，release）：输出层列对称
  时 `expanded = 2`、`deduped = 40_319`、`1.37 s`，列不对称时 `expanded = 561`、
  `deduped = 39_760`、`1.37 s`——瓶颈是根层扫 `10_321_920` 个候选，不是展开。
  生产预算下的验收锚点是 `canonicalize_accepts_degenerate_eight_hidden_rows_under_budgets`
  （release `1.38 s`；debug `13.8 s` 故标 `#[ignore]`）。同一轨道的验收锚点是
  `canonical_form_is_orbit_invariant_at_eight_rows`（release `1.18 s`）：规范网
  再规范不动，换位 + 取反 + 改 scale 后仍落到同一规范网。所以 8 行保留在界内、
  接受约 1.4 秒，不做按层内容的缓存。枚举阶段按“同内容行”去重
  也不成立——换行会同时换
  下一层对应列，本层相同但整网不同（`identical_hidden_rows_still_need_their_own_subtree`；
  Lean 侧 `Layer.swapRowsAtAdj_eq_self` 证同内容行换位在本层恒等），
  所以只能在展开后靠兄弟状态合并。
  产品口径也随之固定（`canonicalize` 模块文档同步写了一份）：`canonicalize` 保持
  显式精确 API，不替换 `normalize`——后者永远成功且快，前者有秒级代价并可能因预算
  报错，设成默认会让普通调用方多一个失败面；9 行单层是明确边界，报错带层号、候选数
  `185794560` 与上限 `12000000`，且发生在搜索开始之前（`stats.nodes == 0`，
  `single_layer_budget_rejects_nine_rows_before_searching`），不静默退化成启发式；
  只枚举隐藏层，因为输出层的行是带标签的输出单元，置换会改变语义；残差层直接拒绝，
  因为 `y = sign(act(x) + x)` 把输入直接加进输出，行置换/取反不再构成 gauge；
  `bias_f32` 只进规范键、不参与语义，键里带位模式是为了不把“同权重不同读数”误判
  为等价。
  局部 tie-break 的失败尝试（出边列、全零行定符号、迭代到不动点）已登记在
  RESULTS；它们说明必须枚举整个轨道，而不是再加行键。跨语言固定锚点
  `lean/GaugeDump.lean` + `crates/trit-wspace/examples/gauge_rule_dump.rs` 由
  `scripts/wsp_gauge_align.py` 逐行比对：6 条 XOR 固定规则 + 18 条三层网
  扫描规则 + 1 条规范化序列 + 1 条 `canonical-net` = 26 条规则 / 594 个用例。
  这些是固定夹具 + 小网穷举，不是任意 DFA/任意网络的 Rust 源码级 refinement；
  规范化本身仍只在 Rust 侧有算法。Lean 侧新增 `WSPCanonicalKey.lean`，把逐层过滤
  用的那条论证抬成定理：`KeyLt.append_of_length_eq`（等长前缀严格更小 ⇒ 拼上任意
  后缀仍严格更小）、`layer_filter_excludes_candidate`（层键更大的候选不可能成为
  全局最小元）、`KeyLt.append_same_left`（层键相等时先后由后缀决定，所以并列候选
  必须全部保留），并有反例 `equal_length_is_necessary` 说明等长前提不能去掉。
  等长前提本身也已证：`KeyLengthShape`（行长之和 + 偏置长度）加
  `Layer.swapRowsAdj_keyShape` / `Layer.swapRowsAtAdj_keyShape` /
  `Layer.negateRowAt_keyShape` / `Layer.negateColAt_keyShape`，说明换位与取反都保住
  这个不变量，`KeyLengthShape.trans` 让它沿有限步复合传递，
  `layer_filter_excludes_swapRowsAtAdj` 就是不需要外部假设的过滤版本。
  再往上是整条 DFS 链：`KeyLt.asymm` / `KeyLt.trichotomy` 之后，
  `levelwise_argmin_not_beaten` 用 `SearchOk` 把“每层取 argmin”描述成归纳结构，
  证明逐层取最小层键拼出的键不会被给定的替代链严格击败。`SearchOk` 只固定一条
  替代链；`ChoicesOf` 把“任意完整路径（每层各选一个候选）”单独定义，
  `LayerwiseArgmin` 定义逐层 argmin，`LayerwiseArgmin.toSearchOk` 说明后者是前者的
  特例，`layerwise_argmin_is_global_min` 对**任意** `ChoicesOf` 路径证明逐层 argmin
  的拼接不被严格击败——这是“搜索返回全局最小元”的完整抽象表述。
  `exists_argmin` / `searchOk_singleton` 证 argmin 必存在，所以逐层过滤不会剪空
  一层；`exists_layerwise_argmin` 沿层数递归构造整条链，`exists_global_minimum`
  把存在性与全局最小性合成一条定理：任意非空、等长的层栈都有逐层 argmin，且不被
  任何完整路径严格击败。
  同一论证也下推到首行：`layerKey_row_decomp` 把层键拆成 `rows :: cols :: 首行 ++ 其余`，
  `first_row_filter_excludes_candidate` 说明同层同形状、首行行键严格更大的候选整条
  层键也严格更大——Rust `choices_at_min_layer_key` 的“首行行号 × 符号位”查表预筛
  由此有了 Lean 依据（原本它是算法里唯一没有模型支撑的剪枝）。
  公理面无 `Classical.choice`、无 `sorry`（新增全局最小性为
  `[propext, Quot.sound]`）。抽象搜索层已经证到“逐层 argmin = 全局最小”，但这不是
  Rust `canonicalize` 的端到端 refinement 定理：Rust `layer_key` 里 `scale` 的 f32
  位模式、`bias_f32` 与 `resid` 不在 Lean 模型内；不过对 `normalize` 之后的普通网
  这三段是**逐位恒定**的尾部（scale 全 1.0、`bias_f32` 为空、`resid` 假），
  `KeyLt.append_same_right` 于是证明“等长键拼上同一个后缀不改变序”，即比较完全由
  三值权重 + 三值偏置前缀决定，模型忽略尾部不丢判别力；Rust 锚点
  `layer_key_tail_is_constant_for_normalized_networks` 核对这个前提。带非空
  `bias_f32` 的网仍是边界：尾部会随行置换移动，键的并列由它决定。置换这一半已由
  `WSPGaugePerm` 的
  `perm_reachable_by_adjacent_swaps` 覆盖（任意 `List.Perm` = 相邻换位复合），
  候选表的规模由同文件的 `signedOrbit_len` 覆盖（`inserts` / `permsOf` 数出 `n!`，
  `allMasks` 数出 `2^n`，笛卡尔积得 `n! · 2^n`，与 `signed_permutation_count`
  同公式，`perm_of_mem_permsOf` / `mem_allMasks` / `signedOrbit_sound` 给出成员
  刻画，`perm_mem_permsOf` 补上反方向：每个 `List.Perm p l` 都落在 `permsOf l`
  里（`eraseFirst` 删首个元素，`eraseFirst_perm` 证置换保持、`eraseFirst_mem_inserts`
  证能插回原位），所以 `mem_permsOf` 是双向的、`mem_signedOrbit` 写成“原表的
  排列 ∧ 长度正确的符号模式”；`permsOf` 无重复也已证（§6）：`inserts_nodup`
  判各插入位置互不相同，`eraseFirst_inserts` 证插进去再抹掉首个元素回到原表，
  于是不同源排列的插入块不相交，`permsOf_nodup` 由 `nodup_flatMap_of_disjoint`
  拼出；`allMasks_nodup` / `signedOrbit_nodup` 同理，`signedOrbit_exact` 给出
  “长度 = `n! · 2^n` 且 `Nodup`”——精确计数，不再依赖 `rows ≤ 6` 的穷举锚点；
  Rust 侧双射复核扩到 7、8 行
  （`signed_permutation_enumeration_is_a_bijection_at_production_sizes`：按
  置换字典序外层 + 符号掩码内层的结构分配唯一槽位、位图查重，并抽样核对
  `signed_permutation_at(index)` 的编号）；编号与候选的具体对应函数已由
  `WSPGaugeIndex` 补上并推进到字典序：`removeAt` / `unrank` 按 factoradic 反排名
  取置换，`unrank_perm` 证界内编号返回真置换，`unrank_inj` 证 `rank < n!` 时单射，
  `permAt` + `maskBits` 把 `(置换, 掩码)` 接回 `signedOrbit`
  （`permAt_mem_signedOrbit`；`maskBits_getElem?` 证第 `i` 位就是
  `(mask >> i) & 1`）。编号顺序也已闭合：`unrank_zero` + `unrank_lex_strict`
  / `permAt_lex_strict` 证编号越大字典序越靠后，`permAt_surjective` /
  `permAt_enumerates_lex` 证 `0..n!-1` 覆盖 `range n` 的全部排列，所以第 `r` 个
  恰好是字典序第 `r` 个；`permsOf` 的插入法顺序只用来计数，不再挡顺序对齐。
  掩码侧同链：`maskBits_succ` 给头分解，`range_two_mul_flatMap` 把 `[2q, 2q+1]`
  的平坦映射对齐到 `range (2n)`，`allMasks_eq_map_maskBits` 证
  `allMasks n = (range (2^n)).map (maskBits n)`（低位在表头、`false` 在 `true`
  前）；`maskBits_image_nodup` / `maskBits_inj` / `maskBits_mem_allMasks` /
  `maskBits_surjective` 给出界内掩码与长度 `n` 布尔表的双射。于是
  `signedCandidate n index = (permAt n (index / 2^n), maskBits n (index % 2^n))`
  把 Rust `signed_permutation_at` 的高位 / 低位拆分抬成模型，
  `signedCandidate_mem_signedOrbit` / `signedCandidate_inj` /
  `signedCandidate_surjective` 合成 `signedCandidate_bijective`：
  `0..n!·2^n-1` 与 `signedOrbit (range n)` 一一对应。
  满射的存在性证明走 core `List.erase` 长度定理，带 `Classical.choice`；可执行
  的 `unrank` / `permAt` / `maskBits` / `signedCandidate` 仍是 choice-free，
  `signedCandidate_surjective` / `bijective` 继承 choice 只用于覆盖性存在证明。
  Rust 侧七个锚点：`factoradic_unrank_matches_lean_model_at_small_sizes` 用 Lean
  `#eval` 生成的 37 个向量逐位核对 `permutation_at`；
  `factoradic_unrank_is_strictly_lexicographic` 在 `0..=8` 行穷举全部编号，断言
  严格递增且 `next_permutation` 正好走到下一个编号；
  `factoradic_rank_round_trips_at_small_sizes` 在同一范围核对 rank 往返；
  `mask_bits_enumerates_all_masks_recursively` 在 `0..=12` 行用独立递归构造复算
  `allMasks`；`signed_candidate_index_round_trips_at_small_sizes` 在 `0..=6` 行由
  `permutation_rank` 与掩码重建 `rank · 2^n + mask == index`；
  `signed_permutation_cursor_matches_index_at_seven_rows` 在 `0..=7` 行边枚举边
  比对生产游标与 `signed_permutation_at`，不物化 7 行 `645_120` 个候选；
  `candidate_layer_gather_matches_production_transform` 在 3/4/5 行层上按
  `perm` / `signs` 独立物化候选层，与生产 `signed_permutation_layer` 逐位对拍。
  编号到真实 `Layer` 的桥接由 `WSPGaugeCandidate` 补上：`signedLayer` 按
  `p r` 取源行、按 `signs r` 决定整行取反，`candidateLayer` 用
  `signedCandidate` 两段实例化；`candidateLayer_mem_layerCandidates` 证每个界内
  编号都落在 `signedOrbit (range rows)` 的物化像里，`signedLayer_keyShape` /
  `layerCandidates_keyShape` 证任意候选层与本层层键等长（`KeyLengthShape`），
  于是逐层过滤的等长前提对真实候选成立。`candidateLayer_zero` 证编号 0 在
  `w` / `b` / `s` 长度一致时就是原层，`layerCandidates_length` 证物化候选表仍恰有
  `rows!·2^rows` 个元素；`mem_layerCandidates` 给出候选表的双向成员刻画（表里
  每个层都恰好是某个带正确长度 `(p, s)` 的 `signedLayer` 像），
  `candidateLayer_w_decomp` + `candidate_first_row_filter`
  把首行预筛实例化到真实候选（带符号首行严格更大 ⇒ 整条层键严格更大）。两条主
  定理只有 `[propext, Quot.sound]`，无 `Classical.choice`。仍未证候选层两两不同，
  也未证 Rust `canonicalize` 的端到端 refinement；`layerKey` 的 f32 尾部结构见
  `WSPGaugeFullKey`，但实际位模式转换仍不在 Lean 内。Rust 侧另加
  `signed_candidate_zero_is_the_identity_transform` 核对编号 0 的恒等变换。

  `WSPGaugePrefilter` 把 `choices_at_min_layer_key` 的两段过滤抬成集合语义：
  `FullKeyMin l i` 是整条层键的 argmin，`FirstRowMin l i` 是带符号首行键的 argmin；
  `fullKeyMin_implies_firstRowMin` 用 `candidate_first_row_filter` 证明首行预筛不会
  丢掉全键最小元，`keptByLayerFilter_iff_fullKeyMin` 把“首行预筛通过 ∧ 整键最小”
  精确化成 `FullKeyMin`；`candidateKeys` / `candidateKeys_equal_length` 把候选键表
  接到 `exists_argmin`，`exists_fullKeyMin` / `exists_firstRowMin` 证过滤不会剪空。
  这些定理仍只有 `[propext, Quot.sound]`，无 `Classical.choice`；首行预筛的谓词
  语义已建模，接进扫描见后面的 `WSPGaugeFilterScan`。

  `WSPGaugeChoice` 把“算出的最小值”接到同一套候选编号：
  `KeyLt_iff_lt` 把自定义字典序对齐到 `List Int` 自带 `<`，`keyLtBool` 用
  `decide` 给出可执行比较（`keyLtBool_eq_true_iff`，公理面只有 `[propext]`）；
  `keyMin?` / `candidateMinKey` 是 choice-free 的列表最小键计算，
  `candidateMinKey_isLayerLowerBound` 证它属于候选键表且是 `IsLayerLowerBound`，
  `candidateMinKey_prunes` 把它代入 `layer_lower_bound_excludes_full_key`，成为
  Rust `min_layer_key` 剪枝的 Lean 版；`keptByMinKey` 按层键等于最小值收集编号，
  `keptByMinKey_iff_fullKeyMin` 证其成员恰为 `FullKeyMin`，
  `keptByMinKey_subset_firstRowMin` 证这些候选全部通过首行预筛。上述主定理仍为
  `[propext, Quot.sound]`，无 `Classical.choice`；`keptByMinKey` 建模集合结果，
  其一遍扫描实现由下一段 `WSPGaugeScan` 覆盖。

  `WSPGaugeScan` 把 `choices_at_min_layer_key` 的 best/kept 循环抬成从左到右的
  扫描：`scanChoices` 维护当前最小键 `best` 和达到它的编号表 `kept`，`ScanInv` /
  `scanChoices_inv` 是循环不变量，`scanChoices_kept_iff_key` 证扫描结束时 `kept`
  恰是键等于 `best` 的候选，`scanChoices_best_eq_candidateMinKey` 把 `best` 接到
  `candidateMinKey`，`scanChoices_kept_iff_fullKeyMin` 得到 `kept` 恰是
  `FullKeyMin` 集合；`exists_scanChoices_best_and_kept_fullKeyMin` 去掉预给
  `best` 的前提，直接给出扫描结果的存在版。`range_nodup_choiceFree` 避开库中
  `List.nodup_range` 的 `Classical.choice`；主定理仍只有 `[propext, Quot.sound]`。
  边界：`scanChoices` 本身不含首行预筛分支；预筛分支由下一段
  `WSPGaugeFilterScan` 接上。

  `WSPGaugeFilterScan` 把首行预筛接进同一套候选编号：`firstRowKey` 是候选带符号
  首行键，`firstRowKeys` / `firstRowMinKey` 是候选首行键表与表上最小值（choice-free），
  `firstRowAllowed` 是“界内且首行键等于最小值”的 allowed 表；
  `firstRowMin_strict_of_not` 证 `FirstRowMin l i` 且 `¬ FirstRowMin l j` 时 `i` 的
  首行键严格小于 `j`，再用 `candidate_first_row_filter` 得整条层键也严格更小，
  所以被预筛丢掉的候选不可能达到最小层键。`filteredIndices` 把预筛写成
  `List.filter allowed` 后交给 `scanChoices`；`scanChoices_filtered_inv` /
  `scanChoices_filtered_kept_iff_key` 保持扫描不变量与 `kept` 精确性，
  `scanChoices_filtered_kept_iff_fullKeyMin` 在 `allowed ↔ FirstRowMin` 下证
  `kept ↔ FullKeyMin`（反向用 `FullKeyMin` 下界 + `candidateKeys_equal_length` +
  `KeyLt.trichotomy`），`firstRowAllowed_iff_firstRowMin` 把具体 allowed 表接到
  `FirstRowMin`，`scanChoices_with_firstRowPrefilter_kept_iff_fullKeyMin` /
  `exists_scanChoices_with_firstRowPrefilter_best_and_kept_fullKeyMin` 给出最终结果。
  边界：`filteredIndices` 是“先过滤再扫描”，Rust 是在同一遍循环里跳过
  `allowed=false`，成员结果相同、代价映射未建模；allowed 的最小值按候选首行键表
  枚举，行键表压缩由下一段 `WSPGaugeRowTable` 接上，内联循环由再下一段
  `WSPGaugeInlineScan` 接上。主定理仍只有 `[propext, Quot.sound]`，无
  `Classical.choice`。

  `WSPGaugeRowTable` 证明 Rust 的 `rows × 2` 行键表压缩与候选首行键表等价：
  `rowKey` / `rowKeys` 是单行带符号键与全部行/符号键；`rowIndex n r s` 给出首行
  恰为 `r`、符号恰为 `s` 的显式候选编号 `r * (n-1)! * 2^n + mask`，
  `permAt_mul_fact_head` 用 `unrank_cons` 直接算 `permAt` 首项（不经过带 choice 的
  `permAt_surjective`），`candidatePerm_rowIndex` / `candidateSigns_rowIndex` 证编号
  落在该行与该符号上。`exists_candidate_rowKey` 证每个行键都出现在候选首行键表里，
  `firstRowKey_mem_rowKeys` 证反向包含，`firstRowMinKey_eq_rowMinKey` 由互相包含 +
  `KeyLt.trichotomy` 得两张表最小值相同；`rowAllowed` 用行表最小值定义 allowed 表，
  `rowAllowed_iff_firstRowMin` 接到 `FirstRowMin`。§6.5.30 后续补下标算术：
  `rowKeys_getElem?` 证行键表在 `r * 2 + sign` 位置恰是 `rowKey l r s`，
  `rowAllowedTable` 是 Rust `allowed` 的行表版本，`rowAllowedTable_getElem?` 证
  该表在下标处取值正是 `rowAllowedAt`，`rowAllowed_eq_table_lookup` 最终把
  `rowAllowed l i` 对到 `allowed[perm[0] * 2 + usize::from(signs[0])]`。
  主定理仍只有 `[propext, Quot.sound]`，无 `Classical.choice`。

  `WSPGaugeInlineScan` 补上 Rust 字面的一遍循环：`scanChoicesAllowed` 先查
  `allowed`，false 直接跳过，true 再走 `best` / `kept` 分支；
  `scanChoicesAllowed_eq_filter` 对任意键表、任意初始 `best` / `kept` 证它等于对
  `List.filter allowed xs` 调 `scanChoices`，证明只按 `allowed i` 分两支并用归纳
  假设；`scanChoicesAllowed_rowAllowed_eq_filtered` 把 `rowAllowed` 接到行表最小值，
  `scanChoicesAllowed_with_rowPrefilter_kept_iff_fullKeyMin` 与存在版给出内联扫描
  的 `kept ↔ FullKeyMin`。`choicesAtMinLayerKey` 按 Rust 返回 `(kept, skipped)`，
  `choicesAtMinLayerKey_skipped` 证 `skipped = count - kept.length`，并明确它包含
  “通过预筛但键非最小”的候选；`choicesAtMinLayerKey_zero_rows` 对齐 Rust
  `rows == 0 || count == 0` 的早退：`rows = 0` 时直接返回全部候选，
  `candidateCount` 恒正使 `count == 0` 分支不可达；`scanChoicesAllowedBounded`
  建模单层扫描预算，`scanChoicesAllowedBounded_eq_none_iff` 证超预算返回 `none`
  且没有部分结果。边界：`search` 的累计扫描预算、节点预算与剪枝状态转移仍未建模；
  主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。

  `WSPGaugeFullKey` 把 Rust `layer_key` 的 f32 尾部显式抽出来：
  `LayerKeyTail` 依次带 `scales` 位模式、`bias_f32` 位模式与 `resid`，
  `fullLayerKey l t = layerKey l ++ t.toKey`。`fullLayerKey_prefix` 证前
  `(layerKey l).length` 位就是三值前缀；`fullLayerKey_lt_of_layerKey_lt` 证前缀
  严格更小时拼任意尾部仍更小；`fullLayerKey_lt_iff` 给出完整判别：前缀更小，或
  前缀相等且尾部更小；`fullLayerKey_eq_iff` 给出相等分解。`LayerKeyTail.toKey_inj`
  在三段长度对齐时把 `toKey` 拆回 `scaleBits` / `biasF32Bits` / `resid`；
  `fullLayerKey_inj_with_tail` 进一步证明：形状合法、`scaleBits` 正好编码 `s`、
  `bias_f32` 位数相同时，完整层键相等可同时恢复整层与尾部，因此 `bias_f32` 与
  残差是层键里可判别的字段，不只是外部注释。f32 尾部只在三值前缀完全相等的平局里
  参与，实际位模式取值由 Rust 测试锚定。主定理为 `[propext, Quot.sound]`，无
  `Classical.choice`。

  `WSPGaugeFullKeyScan` 把完整键接回 `choicesAtMinLayerKey`：`FullKeyMinWithTail`
  用 `fullLayerKey` 定义完整键层内最小元；`candidateLayer_key_length_eq` 证同层
  候选前缀等长；`fullKeyMinWithTail_iff_fullKeyMin` 证尾部逐位相同时完整键
  argmin ⇔ 前缀 argmin；`choicesAtMinLayerKey_kept_iff_fullKeyMinWithTail` 与
  存在版把 `kept` 接到完整键语义。这覆盖 `normalize` 之后的普通网；非归一化网的
  尾部随行置换变化，不在覆盖范围。主定理为 `[propext, Quot.sound]`，无
  `Classical.choice`。

  `WSPCanonicalSearch` 抽出 `search` 的控制骨架：`SearchTree` 的叶子带键，内部
  节点带该子树全部叶子的下界 `lower`；`Sound` 要求每个 `lower` 不被子树任何叶子
  严格小于；`visit` 在 incumbent 严格小于 `lower` 时剪掉整棵子树，否则先左后右
  访问，叶子处用 `keyLtBool` 更新 `best`。`visit_sound` 证从任意可靠的
  `BestSound best seen` 出发，访问后仍是 `seen ++ leaves` 上的可靠 incumbent；
  `visit_some` 证已有 incumbent 时不会静默返回 `none`；`visit_none_mem` /
  `visit_none_no_beat` 证从空 incumbent 出发返回的 `b` 是叶子且树中没有键严格
  小于 `b`。`ofKeys` 把同层候选键表铺成右倾搜索树，`sound_ofKeys` 用 `IsLayerLowerBound` 构造 `Sound`，`visit_ofKeys_no_beat` 给出该层候选中的最小元。`Sound` 的下界证书在真实搜索里由 `WSPCanonicalKey` 的前缀单调性、
  `layer_lower_bound_excludes_candidate` 与 `min_layer_key` 提供；`visit` 不建模
  `stats`、`dedup` 和规则应用；`nodes` / `visitBounded` 建模累计节点预算，
  `visitBounded_result_eq_visit` 证成功返回的结果仍等于无界 `visit`，`visitBounded_some_of_stackNodes_le` / `visitBounded_exists_of_nodes_le` 证预算不少于节点数时一定成功；累计扫描预算
  仍由 `WSPBudget` / `WSPBudgetPair` 单独证明。主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。

  `WSPCanonicalPrefix` 补 `search` 的两条早退：`PrefixOf` 固定前缀关系，
  `KeyLt.append_right` 证前缀更小时拼任意后缀仍更小；`Subtree` 把一个搜索节点下的
  全部叶子连同完成前缀 `pre`、本层候选表 `level`、保留分支候选 `candidates` 一起
  表示，`leaf_prefix` 证每个叶子都经某个本层候选延伸 `pre`。`Subtree.prefix_prune`
  证 incumbent 严格小于 `pre` 时子树没有更优叶子；`Subtree.layer_lower_prune` 用
  `layer_lower_bound_excludes_full_key` 证当前层键严格小于本层下界时子树没有更优
  叶子；`PruneAt` 把两条早退写成证书，`PruneAt.all_above` 证任一证书都精确。
  `candidates` 表示已过滤到本层最小键的分支，过滤精确性仍由 `WSPCanonicalKey` 与
  `WSPGaugeInlineScan` 负责；这里不重建 `Net`、`layer_choices`、`dedup`、`stats`，
  也未与节点预算合成同一递归状态机。主定理为 `[propext, Quot.sound]`，无
  `Classical.choice`。

  `WSPCanonicalLayerSearch` 把 `search` 的逐层状态转移变成可执行枚举：
  `keysAtMin` 用 `keyMin?` 算最小值并保留全部并列最小候选；`allPaths` 是每层任选
  一个候选的全部完整路径，`layerPaths` 是每层只从 `keysAtMin` 取候选的全部路径。
  `keysAtMin_subset` / `keysAtMin_min` 证保留候选属于本层且本层没有更小键；
  `layerPaths_pathArgmin` 证每条保留路径逐层都是 argmin；
  `layerPaths_mem_global_min` 证它不被 `allPaths` 中任何完整路径严格击败；
  `exists_layerPaths` / `exists_layerPaths_global_min` 证各层非空时路径表非空，并
  存在一条逐层 argmin 且全局最小的路径。边界：`levels` 仍是抽象逐层候选键表，
  下一层候选随上一层选择改变、`Net`/`dedup`/`stats` 与累计预算未进入模型。主定理
  为 `[propext, Quot.sound]`，无 `Classical.choice`。

  `WSPCanonicalStateSearch` 把“下一层候选依赖上一层选择”显式参数化：
  `pathsFrom step finish n s` 按 `step` 任选分支走 `n` 步；`minBranches step s`
  只保留本步最小层键的分支；`layerPathsFrom` 每步只走 `minBranches`。
  `layerPathsFrom_subset_paths` 证过滤路径仍是完整路径；`minBranches_best` 证本步
  非空时至少留下一个最小分支，且本步没有分支的层键严格小于它。具体实例
  `layerBranches` 的分支键是 `layerKey (candidateLayer l i)`，子状态是
  `candidateNextLayer L1 l i :: post`（丢掉当前已处理层）；
  `layerBranches_child_length` 证每步层数减一，递归对齐 Rust `search(layer+1)`；
  `layerBranches_keys` 证分支键表恰是 `candidateKeys l`，
  `layerBranches_uniform_of_shape` 在层形状合法时证分支键等长。边界：这里只证
  单步 argmin 保留；`Live` / `live_paths` / `live_layerPathsFrom` 证每步有分支时
  路径表不空；`exists_layerPath_not_lt` 证任一条完整路径都被某条保留路径严格更小
  或不被它更大；`exists_layerPath_global_min` 在不变量保住分支、且不变量状态的分支
  键等长时，在保留子树中再取一次最小，得到不被任何完整路径严格击败的保留路径。
  `LayerShaped` / `StateShaped` 写成形状不变量，
  `candidateLayer_shaped` / `candidateNextLayer_shaped` 证候选与列动作都保住它，
  `live_layerBranches` 证层数足够时状态机是活的，`layerBranches_exists_global_min`
  给出真实层栈上的全局最小实例，`layerBranches_min_eq` 进一步证过滤搜索的
  `keyMin?` 等于全路径的 `keyMin?`。`KeyLt.trichotomy_total` 提供无长度前提的三分。
  `removePair` / `dedupBranches` 把 Rust `search` 的兄弟去重抽成按
  `(分支键, 子状态键)` 保留第一次出现；`exists_mem_dedupBranches` 证每个被去掉的
  分支都有同键保留分支，`dedupPathsFrom` 是去重后的路径表，
  `exists_dedupPath_value_eq` 与 `keyMin?_dedupPaths_eq_layerPaths` 在“子状态键
  相等蕴含子树路径集合相同”的同余前提（`hcong`）下证去重不改变每条路径的值与最小
  键；`dedupBranches_ne_nil` / `live_dedupPathsFrom` 证去重不剪空，
  `dedupBranches_length_le` / `dedupBranches_length_add_dropped` 把长度差接到
  `stats.deduped`，`dedupBranches_pairs_nodup` / `mem_pair_dedupBranches` 证去重后的
  pair 表无重复且成员集合与输入相同，`removePair_eq_self_of_not_mem_pair` /
  `dedupBranches_eq_self_of_pairs_nodup` / `dedupBranches_idem` 证无重复时去重是
  恒等、且去重幂等，`filteredAt` / `dedupedAt` / `keptAt` 与
  `filtered_add_deduped_add_kept` 给出单节点 `扫描 = 过滤 + 去重 + 展开` 的计数
  守恒（对应 Rust `stats.scanned` / `filtered` / `deduped` 与子节点数），
  `scannedTotal` / `filteredTotal` / `dedupedTotal` / `keptTotal` 与
  `scannedTotal_eq_sum` 把同一守恒沿过滤搜索树累加，`keyCostTree` /
  `scanWork_keyCostTree` / `walk_keyCostTree_contract` 把累计扫描量接成
  `BudgetPair.CostTree` 的 `scanWork`，并证 `BudgetPair.walk` 成功当且仅当扫描
  预算覆盖 `scannedTotal`（另需节点预算）；`keys_keyCostTree` 证树叶键表恰是去重
  路径的拼接键，`walk_keyCostTree_min` / `exists_walk_keyCostTree_min` 进一步证
  预算足够时返回的 `keyMin?` 仍是过滤搜索的最小键，
  `keyMin?_dedupPaths_eq_layerPaths_of_injective` 在 `key` 单射时直接消掉 `hcong`。
  边界：`key` 是抽象代表元，这一段只给抽象层结论；真实 `net_key` 的单射见下段。
  `Net` 的 `stats` 与累计预算未进入模型。主定理为 `[propext, Quot.sound]`，无
  `Classical.choice`。

  `WSPCanonicalNetKey` 补上 `net_key` 单射：`map_toInt_inj` /
  `weightKey_inj_aux` 证行主序权重键在等宽行上单射，`layerKey_inj_of_shaped` 证
  形状合法的两层骨架键相等即 `rows`/`cols`/`w`/`b` 相等，`scaleKeys_inj` 证
  `s` 的分子/分母编码单射，`fullLayerKey_inj_of_shaped` 与
  `netKey_inj_of_state_shaped` 把单射抬到完整层键与整网键。
  `layerBranches_dedup_min_eq` 据此消掉 `hcong`，证 `net_key` 去重不改变过滤
  搜索最小键；`walk_keyCostTree_none_iff` 证预算不足恰好 `none`，
  `layerBranches_walk_min_all` 证有界 `walk` 的最小键等于全候选路径最小键；
  `layerBranches_walk_searchBest_key` 进一步把预算成功返回的 `keyMin?` 与
  `searchBest` 的选中键接在同一个等式上。
  `concatKeys_map_append_tail_lt_iff` 证逐块同尾拼接保持 `KeyLt`，
  `netKey_eq_concatKeys_append_tail_of_uniform` 把同尾整网键展开成逐块拼接，
  `netKey_lt_iff_skeleton_lt_of_uniform` 在“同尾 + 逐位层键等长”下证整网键
  的严格序等价于骨架键拼接的严格序。`layerDims` / `StateDimsEq` 记录逐位维度，
  `layerBranches_child_dims` 证候选分支保维度，
  `layerBranches_blockLengths_eq_of_dims` / `layerBranches_blockLengths_getD`
  据此推出逐位块长相等，`layerBranches_path_blocks_lt_iff` 把真实路径的
  逐位等长前提消掉。`fullPathsFrom` / `layerFullBranches` / `layerFinishFull`
  建立携带 `(骨架块, scale 尾)` 的路径模型，`mem_pathsFrom_of_mem_fullPathsFrom`
  把骨架投影映回 `pathsFrom`；`concatKeys_map_pair_append_lt_iff` /
  `layerFullPaths_lt_iff` 在逐位块长与逐位尾相等时证完整键序 = 骨架序。
  边界：`netKey` 只覆盖 Lean `Layer` 的字段，`bias_f32` / 残差仍由
  `WSPGaugeFullKey` 尾部模型锚定。`LayerUniformScale` / `StateUniformScale`
  与 `candidateLayer_uniform` / `candidateNextLayer_uniform` 把均匀 scale
  保持到候选分支，`layerFullPaths_tail_eq_of_dims_uniform` 再把它沿完整路径
  归纳到叶子，`layerFullPaths_lt_iff_of_uniform` 因此给出真实路径
  `(骨架 ++ 尾)` 与骨架的整串序等价，块长与尾相等均不再是外部前提。
  `unitScaleLayer` 把 `normalize_rules` 的 scale 后置条件建模为每层
  `s = replicate rows 1`；`setOnes` / `setScalesOneLayer` 逐行改 1，
  `scaleRulesUpTo` 是对应的 `setScale` 规则序列，`scaleRulesUpTo_eq_unitScale`
  证它执行完恰好得到 `unitScaleLayer`；`stateUniformScale_unitScale` 证任意
  层表逐层归一后自动 `StateUniformScale 1`，`layerFullPaths_lt_iff_unitScale`
  不再要求入口假设。结构规则的均匀保持也已抬到规则级：`swapTwo_replicate` /
  `swapTwoAt_replicate` 证全相同列表做相邻交换仍是原列表，
  `Layer.swapRowsAdj_uniform` / `Layer.swapColsAdj_uniform` /
  `Layer.swapRowsAtAdj_uniform` / `Layer.swapColsAtAdj_uniform` /
  `Layer.negateRowAt_uniform` / `Layer.negateColAt_uniform` 逐层保持，
  `swapAdjacentAt_uniform` / `swapAdjacentRowAt_uniform` / `negateRowAt_uniform`
  沿层位置归纳到状态；`Layer.setScale_uniform` / `setScaleAt_uniform` 证把某行
  覆盖成 `q` 仍保持“每层全为 `q`”。`RulePreservesUniform` 把条件静态化，
  `gaugeRule_apply_uniform` 证单条规则保持，`applyRules_uniform` 沿规则表归纳；
  `scaleRulesUpTo_preserves` 证逐行 scale 序列满足该条件。逐层交错时用
  `PrefixUniform` 记录“前 `k` 层已均匀”：`prefixUniform_swapAdjacentAt` /
  `prefixUniform_swapAdjacentRowAt` / `prefixUniform_negateRowAt` 证第 `k` 层
  结构规则只改本层行与下一层列，下一层列不碰 `s`，故 `pre ++ [l]` 前缀保持
  均匀；`structuralRules_prefixUniform` 沿同层规则表归纳，
  `scaleThenStructural_prefixUniform` 再把“本层 scale 归一 + 同层结构规则”
  合成一个块，块后前缀多一层且均匀为 1。`applyRules_append` 给递归拼接提供
  复合律；`swapAdjacentAt_length` / `swapAdjacentRowAt_length` /
  `negateRowAt_length` / `setScaleAt_length` / `GaugeRule.apply_layers_length` /
  `applyRules_layers_length` 证规则不改层数；`swapAdjacentAt_rows` /
  `swapAdjacentRowAt_rows` / `negateRowAt_rows` / `setScaleAt_rows` 证规则不改
  各层 `rows`，`GaugeRule.apply_rows` / `applyRules_rows` 抬到任意规则表，
  给递归后继层的 `rows` 表提供不变量。
  `Layer.swapRowsAdj_shaped` / `swapRowsAtAdj_shaped` / `swapColsAdj_shaped` /
  `negateRowAt_shaped` 证结构规则保住 `LayerShaped`，
  `swapAdjacentAt_shaped` / `swapAdjacentRowAt_shaped` / `negateRowAt_shaped`
  再抬到 `StateShaped`，`structuralRules_shaped` 证同层结构规则表整体保形状；
  `stateShaped_unitScaleAt_head` 覆盖当前层 scale 归一后的整栈形状。
  `normalizeRuleListRows` 按各层 `rows` 表递归生成 `[scaleRulesUpTo k rows] ++
  struct k`，最后一层只做 scale；`normalizeRuleListRows_prefixUniform` 对任意
  逐层结构规则表把前缀均匀从 `k` 推到 `k + L.length`，递归步用
  `take (k+1)` / `drop (k+1)` 拆出新前缀与后缀，并用 `applyRules_rows` 把后缀
  `rows` 表接回 `ih`；`normalizeRuleListRows_stateUniform` 取空前缀与 `k = 0`，
  得任意形状良好的层表经完整递归表归一后整栈 scale 全为 1。
  `firstNonzero` 逐行先看权重后看偏置，`negateRows` 选出首个非零为 `False`
  的行，`negateRulesFor` 生成该层 `NegateRow` 表并证成员只能是对应取反规则；
  `structuralRulesFor` 把一层写成 `negateRulesFor l k ++ swaps.map
  (swapAdjacentRow k)`，`structuralRulesFor_allowed` 证每条成员都在该层允许的
  三种结构规则内；`structuralRuleTable` 按层表逐层取表，
  `structuralRuleTable_allowed` 给整张表的前提，
  `normalizeRuleListRows_stateUniform_rustShape` 直接把这一类 Rust 形状规则表
  代入递归定理。
  范围区分：scale 均匀性对 `swaps` 的具体内容不敏感，定理对任意
  `swaps : Nat → List Nat` 成立，Rust 冒泡 pass 的真实换位序列无需在 Lean
  里重新生成也自动被覆盖。行序规范形已推进到可执行比较器 + 具体排序排列 +
  不动点：
  `WSPGaugeRowSort` 的 `RowKeyLe` / `rowKeyLeBool` 把 `row_key` 字典序做成
  choice-free 的 Bool 比较（`rowKeyLeBool_eq_true_iff`、`rowKeyLe_trans` /
  `rowKeyLe_total`），`rowOrder` 用 `List.mergeSort` 给出排列，
  `sortLayer_sorted` 证 `SortedRowKeys (sortLayer l)`（逐对序），
  `sortedRowKeys_iff_adjacent` 把它与 Rust oracle 测试检查的“相邻行键非降”
  接上，
  `sortLayer_eq_applySwaps` 把该排列实现成具体相邻换位序列，
  `structuralRulesFor_target_sorted` 再把“取反 + swap”的单层结构块接到真实
  `GaugeRule` 执行后的目标层。
  `rowKey_eq_row` 证等键行在均匀 scale 下完全相同，`sortLayer_shaped` /
  `sortLayer_uniform` 证排序保持形状与均匀 scale，`rowOrder_sortLayer` /
  `sortLayer_idem` 证 `sortLayer (sortLayer l) = sortLayer l`，即行序规范形
  是排序的不动点，对应 Rust `normalize_is_idempotent_on_random_nets` 的行序
  部分；`normalizeLayer_target_sorted` 进一步把“逐行 `setScale` 到 1 +
  取反 + `sortSwaps` 换位”的整层块一次执行后的目标层证成
  `sortLayer ((unitScaleLayer l).applyNegs (negateRows (unitScaleLayer l)))`，
  且同时满足 `SortedRowKeys` 与 `LayerUniformScale 1`；`normalizeLayerStep_safe_forward`
  进一步证明同一整层块 `RulesSafeL` 且保持整网前向输出逐位不变。
  状态依赖多层也已闭合：`layerNormalizeSwaps` 依据当前层取反后的行序生成换位，
  `layerNormalizeNext` 对下一层做列取反 + 列换位，
  `normalizeLayersStateful` / `normalizeRuleListStateful` 用“已处理前缀 `pre` +
  当前层 + 剩余层”递归，`normalizeRuleListStateful_layers` 证执行后的层表精确
  等于语义模型，`normalizeRuleListStateful_safeL` 证整体 `RulesSafeL`（归纳中
  显式携带块后形状），`normalizeRulesStateful_forward_eq` 把整表前向不变接上。
  规范形也已抬到整表：`layerNormalizeTarget_sorted` / `_uniform` 证单层目标层
  无条件有序且 scale 全 1，`normalizeLayersStateful_sortedExceptLast` /
  `normalizeLayers_uniform` 证语义 normalize 的隐藏层全部有序、所有层 scale
  全 1，`normalizeRulesStateful_target_sorted` 把它接到真实规则执行后的层表。
  端到端 `normalize` 也已建模：`foldl_seq_apply` / `foldSeqRules_apply` 证左嵌套
  `Seq` 折叠等价于按表执行，`normalizeNet_layers` 证 `normalizeNet` 的层表精确
  等于 `normalizeLayers`，`normalizeNet_forward` 证前向逐位不变，
  `normalizeNet_target_sorted` 给隐藏层有序与全层 scale 为 1。单条规则的
  `Safe` 也接上了：`foldl_seq_safe` / `rulesSafeL_foldSeqRules_safe` 把
  `RulesSafeL` 传到左嵌套 `seq`，`normalizeNet_rule_safe` 给出 Rust
  `normalize_rule` 返回规则上的 `Safe`。排序唯一性已闭合：
  `rowKeyLe_antisymm` 给行键序反对称，`applySwaps_perm` / `_uniform` /
  `_shaped` 证整行换位是排列且保持均匀 scale 与形状，`rowKey_eq_row_cross` /
  `layer_eq_of_rowKeys_eq` 把“行键表相同 + 形状/均匀 scale”推到层相等，
  `rowKeys_sortLayer` / `rowKeys_applySwaps_perm` 接上行键表排列，最终
  `applySwaps_eq_sortLayer_of_sorted` 证任意把行排成 `SortedRowKeys` 的整行
  换位结果都等于 `sortLayer`。因此 Rust 冒泡排序的**结果**与 Lean `mergeSort`
  已一致；`layerNormalize_swaps_eq_target` 进一步把它接到真实单层 normalize：
  置 1 + 取反后的层，任意排成 `SortedRowKeys` 的换位结果都等于
  `layerNormalizeTarget`。冒泡循环本身也已建模（`WSPGaugeBubble`）：
  `goSplit` / `sort` 复刻 Rust 外层 pass 与内层相邻比较交换，`sort_sorted`
  只假设 `le` 自反、传递、全序即证输出有序，实例化 `rowKeyLeBool` 得
  `sortKeys_sorted`；层上 `keyedRows` 把行键与行号配对，`bubbleOrder` 是
  冒泡产生的行号排列，`bubbleSortLayer` 按该排列重排整行，`rowKeys_applySwaps`
  证行键表与整行换位交换，`bubbleSortLayer_sorted` 给出 `SortedRowKeys`，
  `bubbleSortLayer_eq_sortLayer` 再由唯一性落到 `sortLayer`。Rust 真实循环也
  已逐字建模（`WSPGaugeBubbleRust`）：`rustStep` / `rustPass` /
  `rustBubbleOrder` 直接带 `keys` 与 `order` 数组，`rustBubbleKeys_perm` 证
  它只是重排；`rustScan` 把内层展开成携带较大者的扫描，`rustScan_map` 与
  `rustPass_zero_eq_pass_of_nonempty` 证单个 pass 的键序列正好是 `Bubble.pass`；
  `rustPass_append_suffix_pass` / `foldl_rustPass_append_shift` 把已排好的后缀
  固定，`rustBubbleFrom_map` 对任意初始 `order` 归纳出整个外层折叠 =
  `Bubble.sort`，最终 `rustBubbleKeys_eq_sortKeys` 对任意行键表给出
  `rustBubbleKeys keys = sortKeys keys`。配对版 `rustBubbleFrom_keyed` /
  `rustBubbleOrder_keyed` 把 `(行键, 行号)` 一起排序，
  `rustBubbleOrder_eq_bubbleOrder` 进一步证任意层上
  `rustBubbleOrder (rowKeys l) = bubbleOrder l`，最终 `order` 数组与 Lean
  冒泡排列逐项相等；`applySwaps_rustBubbleOrder` 让 `permSwapsAux` 序列作用在
  `range rows` 上回到同一 `order`。`sortExec_eq_sort` 仍给内核 `decide`
  提供显式燃料，`rustBubbleKeys_eq_sortKeysExec_small` 在长度 ≤ 4、字母表
  `{[], [-1], [0], [1]}` 的全部 341 个行键表上保留独立有限证书。
  逐 step / pass 的键序列、最终键表与最终 `order` 数组已全域对齐。
  `rustBubbleSwaps_ne_permSwapsAux` 进一步用三行降序键表
  `[[1], [0], [-1]]` 证明两套相邻换位串**不相等**：Rust 为 `[0, 1, 0]`，
  `permSwapsAux` 为 `[1, 0, 1]`，但最终 `order` 都是 `[2, 1, 0]`。因此序列级
  相等不是待证缺口，而是已登记的负结果；共同可对拍的不变量是最终排列。
  `Safe` 与 Rust `GaugeRule::check` **不是**逐位等价：`Safe` 允许
  相邻层只有 1 行/1 列，而 Rust `patch` 的 `require_cols(..., 2)` 与
  `Edit::SwapRows` 会拒绝。新增 `WSPGaugeRuleCheck.SafeChecked` 把边界显式补上：
  `SwapAdjacent` 需 `2 ≤ L0.rows` 且 `2 ≤ L1.cols`，`SwapAdjacentRow` 需
  `row + 1 < L0.rows` 且 `row + 2 ≤ L1.cols`，`NegateRow` 需
  `row < L1.cols`，`SetScale` 需层存在且 `row < L0.rows`；`safeChecked_safe`
  证加强版仍推出原 `Safe`，`safeChecked_forward_eq` 直接复用前向不变性。
  `safe_swapAdjacent_1x1` / `not_safeChecked_swapAdjacent_1x1` 与
  `safe_swapAdjacentRow_1x1` / `not_safeChecked_swapAdjacentRow_1x1`
  在 `1×1` 层栈上机器检查地复现原负结果；Rust
  `gauge_check_bounds::swap_adjacent_check_needs_two_rows_and_cols` 用同一组形状
  锚定 `check` 的接受/拒绝。原 `Safe` 保持较弱口径，候选规则序列尚未整体
  切换到 `SafeChecked`。Rust
  `normalize_sorts_hidden_rows_and_flips_first_nonzero` 用 oracle
  测试锚定该性质（隐藏层行键升序、首个非零不再为 Neg），
  `normalize_is_idempotent_on_random_nets` 进一步断言第二次 normalize 不再改写。
  Rust
  `normalize_rules_are_blocked_by_layer_and_phase` 锚定规则表的
  逐层分块顺序（每层先 scale，再取反，最后换位；输出层只有 scale），对应
  `normalizeRuleListRows` 的拼接形状；`first_nonzero` 的取反选择与规则形状
  已经建模。Rust `normalize_rules_only_use_uniform_preserving_edits` 检查生成表
  确实只含 `SetScale 1`、`NegateRow` 与 `SwapAdjacentRow`，并断言结构规则只落在
  隐藏层。Rust `layer_key_tail_is_constant_for_normalized_networks`
  断言 normalize 后每层 scale 全为 1。端到端逐网相等仍靠 Rust oracle 测试。
  主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。

  相邻换位这一半由 `WSPGaugeRule` 接上：`Layer.applySwaps` 依次做整行换位，
  `applySwaps_eq_signedLayer_false` 证 `w` / `b` / `s` 长度一致时换位结果就是
  `p = applySwaps idxs (range rows)` 的无符号候选层，
  `exists_applySwaps_eq_signedLayer_false` 把任意 `List.Perm p (range rows)` 变成
  具体换位组。单行取反由 `negateRowAt_eq_signedLayer_single` 接上，
  `negateRowAt_signedLayer` 把任意候选层的单行取反化成符号位翻转，
  `applyNegs_eq_signedLayer` 再把任意一串取反化成符号位折叠，
  `applySwaps_applyNegs_eq_signedLayer_false` 把换位与取反拼成同一个候选层；
  `exists_applyNegs_eq_signedLayer` 与 `exists_applySwaps_applyNegs_eq_signedLayer`
  进一步证明任意 `signs`、任意 `List.Perm p (range rows)` 都存在具体的取反、换位
  序列。这些定理都只有 `[propext, Quot.sound]`，不依赖 `Classical.choice`。
  `WSPGaugeRuleAlg` 再把存在性变成可执行序列：`bubbleToFront` 把目标行冒泡到表头
  并返回换位下标，`permSwapsAux` 按置换逐项冒泡，`permSwapsAux_eq` 证它把 `order`
  变成任意 `perm`；`candidateSwaps` / `candidateNegs` 由 `candidatePerm` /
  `candidateSigns` 直接生成规则序列，`candidateSwaps_lt` / `candidateNegs_lt` 证
  两段序列的每个下标都 `< rows`，`candidateNegs_nodup` 证取反序列不含重复行，
  `applyNegs_candidateNegs` 证它把全 `false` 的符号位翻成候选符号表，
  `candidateSwaps_applyNegs_eq_candidateLayer`
  证「候选编号 → 具体 swap + negate 序列 → 真实候选层」逐位相同。规则顺序对齐
  Rust `signed_permutation_rules`（先逐项冒泡换位，再按行号升序取反），两条主定理
  仍只有 `[propext, Quot.sound]`。边界：端到端 `canonicalize` refinement 仍未证，
  整条规则序列对拍仍在 Rust `adjacent_swap_rules_realize_signed_permutation`。
  `WSPGaugeRuleNet` 再把序列抬到 `Net` 事务层：`candidateRules` 把两段序列包成
  真实 `GaugeRule` 列表，`fold_swapAdjacentRowAt_prefix` /
  `fold_negateRowAt_prefix` 证连续规则只把目标层换成 `Layer.applySwaps` /
  `Layer.applyNegs`；精确版 `fold_swapAdjacentRowAt_prefix_exact` /
  `fold_negateRowAt_prefix_exact` 同时给出下一层的 `Layer.applyColSwaps` /
  `Layer.applyColNegs`，余层完全不变。`candidateRules_apply_target` 证
  `net.layers = pre ++ l :: L1 :: post` 时执行完整列表后第 `pre.length` 层就是
  `candidateLayer l index`；`candidateRules_apply_next` 进一步证下一层就是
  `candidateNextLayer L1 l index`（先列换位、再列取反）。主定理仍只有
  `[propext, Quot.sound]`。`WSPGaugeRuleSafe` 补上 `Safe` 前提：`Shape l L1`
  给目标层与下一层的行长约束，`shape_swap` / `shape_negate` 保持形状，
  `swapRule_safe` / `negateRule_safe` 落到单条 `GaugeRule.Safe`；`RulesSafeL` 逐条
  推进层表，`swapRules_safeL` / `negRules_safeL` 证两段序列分别安全，
  `fold_swap_shape` 给换位后的下一层形状，`rulesSafeL_append_intro` 拼接，
  `candidateRules_safeL` 合成完整候选规则列表的安全；`rulesSafeL_forward_eq` /
  `candidateRules_forward_eq` 接 `GaugeRule.forward_eq` 得整网前向输出逐位不变；
  `candidateRules_apply_target_and_forward_eq` 再把目标层 = `candidateLayer` 与前向
  不变合成一条结论（另需 `l.s` 与 `rows` 等长）。normalize 侧补了逐块安全：
  `setScaleOne_safe` / `scaleRulesUpTo_safe` 证 scale 块安全，
  `negateRows_lt` / `negateRulesFor_safeL` 证取反块安全，
  `fold_negate_shape` / `applyNegs_rows` 给取反后的形状与行数，
  `structuralRulesFor_safeL` 把“取反 + 任意有界相邻换位”整块接到 `RulesSafeL`，
  `scaleRulesUpTo_forward_eq` / `structuralRulesFor_forward_eq` 再给两块各自
  保持任意输入上的前向输出。Rust
  `normalize_rules_check_before_apply_on_evolving_net` 逐条在 evolving scratch
  上先 `check` 再 `apply`，并断言整串执行后前向不变。
  边界：逐层块已闭合到 `scaleThenStruct_safeL_stackShaped`（先 scale、再任意
  有界结构表，整体 `RulesSafeL` 且保持 `StackShaped`）；整条递归
  `normalizeRuleListRows` 也已闭合：`applyRules_struct_prefix` 证结构块只改
  当前两层而尾部 `rest` 原样保留，`normalizeRuleListRows_safeL_stackShaped`
  用 `orig` / `cur` 两套逐层 `rows` 相同的层表归纳，把 `StackShaped` 接到
  `k+1`；`normalizeRuleListRows_structuralRuleTable_safeL_stackShaped` 直接
  覆盖 Rust 形状规则表。`Safe` 仍不是 Rust
  `GaugeRule::check` 的逐位等价。这些定理仍只有
  `[propext, Quot.sound]`，无 `Classical.choice`；端到端 refinement 仍未证。
  `WSPCanonicalNormalizeSearch` 把 `layerBranches_min_eq` 接到真实 `normalize`
  输出：`layerNormalizeTarget_shaped` / `layerNormalizeNext_shaped` 证单步归一化
  保 `LayerShaped`，`normalizeLayers_stateShaped` 归纳到整栈，
  `normalizeLayers_stackShaped` 进一步保 `StackShaped`（`shape_normalize_next`
  接单层尾部，`shape_normalize_target` 接递归右侧，列动作由
  `shape_applyColNegs_left` / `shape_applyColSwaps_left` 吸收），
  `normalizeNet_layers_stackShaped` / `normalizeNet_layers_uniform` 把这些落到
  真实 `normalizeNet` 层表；`normalizeNet_zipper_chooseFirstMin_fullNet` 把
  first-min zipper 直接接到真实归一化输出，给出完整最小网；
  `zipper_statePaths_keys_eq_fullPaths` 把 zipper 全候选键表与
  `fullPathsFrom layerFullBranches` 的完整键表逐项对齐，
  `fullPaths_map_fst_eq_pathsFrom` / `fullPaths_skeletonKeys_eq_pathsFrom_keys`
  再把完整路径树投影回 `pathsFrom layerBranches` 的路径树和骨架键表；
  `fullPaths_min_skeletonKey_eq_pathsFromMin` 把完整键最小的路径传到骨架键，
  `zipper_chooseFirstMin_skeletonKey_eq_pathsFromMin` /
  `normalizeNet_zipper_skeletonKey_eq_pathsFromMin` 再把 first-min 选中网接到
  过滤搜索最小键；`layerZipperStep_keys_eq_range_map` 与
  `keptByMinKey_pairwise_lt` / `_sublist_range` 对齐 Rust `kept` 的编号升序；
  `keyMin?_map_append_tail_of_length` /
  `keyMin?_map_fullLayerKey_candidates` 把层内最小值搬到完整层键，
  `layerZipperKeptStep_eq_keptByMinKey` 在均匀 scale 下逐分支证 zipper 的
  kept 分支恰是 Rust `keptByMinKey` 编号升序展开；
  `layerZipperKeptStep_eq_minBranches` 把它接到 `minBranches`，
  `statePathsFrom_zipperKept_eq_stateLayerPaths` 再沿步数归纳证逐层 kept 的
  zipper 递归路径表就是 `stateLayerPathsFrom layerZipperStep`；
  `zipper_stateLayerPaths_min_eq` 证过滤与全候选 zipper 的最小整键相同，
  `zipper_chooseFirstMin_stateLayerPaths_state_eq` 再用 `netKey` 单射与 `pre`
  长度定出同一个 first-min 状态，
  `normalizeNet_zipper_chooseFirstMin_stateLayerPaths_state_eq` 把它接到真实
  归一化输出，`normalizeNet_zipper_chooseFirstMin_filtered_fullNet` 给出过滤选中
  网整键等于全候选最小键的存在形式；
  `normalizeLayers_length` 证层数不变，`normalizeLayers_layerBranches_min_eq`
  给出“归一化输出上过滤搜索最小键 = 全路径最小键”，
  `normalizeNet_layerBranches_min_eq` 经 `normalizeNet_layers` 落到
  `(normalizeNet L).layers`。边界：这不是“`normalize` 前后搜索最小键相同”，
  也不是“`canonicalize` 选中的网就是最小网”；`layerBranches` 的子状态现已丢掉
  已处理的当前层（`candidateNextLayer L1 l i :: post`），
  `layerBranches_child_length` 证每步层数减一，`n > 1` 的递归与 Rust
  `search(layer+1)` 对齐，不再重复处理已处理层；状态路径 / 完整网恢复由
  `WSPCanonicalStatePath` 与 `WSPCanonicalNetZipper` 补上；`normalize` 前后
  搜索最小键相同已被单层反例 `normalizeNet_single_layer_searchMin_ne` 否定
  （`netKey` 含 `scaleKeys`，归一化把 scale 变为 1），不再作为待证目标。
  `WSPCanonicalStatePath` 先补通用状态路径：`statePathsFrom` 与 `pathsFrom` 同构，
  叶子带回最终状态，`stateLayerPathsFrom` 只走 `minBranches`；两条 `_keys` 定理把
  状态路径投影回原键路径；`chooseMinState?` 按 `concatKeys` 选最小状态（相等保留
  最后一个），`chooseFirstMinState?` 则保留第一个，对应 Rust 的严格 `<`；
  `chooseMinState?_key` / `chooseFirstMinState?_key` 证整键等于 `keyMin?`，`_mem`
  证状态来自原表，`chooseFirstMinState?_isSome` 给非空表的存在性；
  `layerBranches_statePaths_min_eq` 把过滤状态路径的最小整键接到全状态路径。
  边界：叶子状态仍是剩余后缀，完整 `Net` 恢复由 `WSPCanonicalNetZipper` 的前缀
  累积模型补上。
  `WSPCanonicalNetZipper` 把状态改成 `(pre, cur)`：每步把候选层追加到 `pre`、
  用 `candidateNextLayer` 改写并丢掉 `cur` 的当前层，叶子整网为 `pre ++ cur`，
  键用 Rust 同款 `netKey`。`layerZipperStep` / `layerZipperFinish` 逐字对应
  Rust `search`；`zipper_statePaths_fullKey` 证路径键等于最终整网键，
  `zipper_statePaths_pre_length` / `_cur_length` 证 `pre` 累积 `n` 层、
  `cur` 剩 `L.length - n` 层；`zipper_chooseFirstMin_fullKey` /
  `zipper_chooseFirstMin_fullNet` 给出 `chooseFirstMinState?` 选中状态是一张长度
  等于输入层数、`netKey` 等于全部 zipper 路径最小键的完整网；并列保留第一个。
  公理面为 `[propext, Quot.sound]`，无 `Classical.choice`。边界：Rust `search`
  的真实分支顺序 / 原地改写顺序是否与 zipper 的 `List.range (candidateCount l)`
  完全一致尚未逐分支对拍，当前结论是“同序下选中同一张最小网”。
  §6.5.30 后续补上选中网自身的骨架键：`candidateLayer_dims` /
  `candidateNextLayer_dims` 给单步维数不变，`zipper_statePaths_dims` 归纳到
  任意状态路径；`candidateLayer_uniform` / `candidateNextLayer_uniform` 给单步
  均匀 scale 不变，`zipper_statePaths_uniform` 归纳到路径；于是
  `netKey_lt_iff_skeleton_lt_of_dims_uniform` 证同维、同均匀 scale 下整网键序
  等价于骨架键序，`zipper_statePaths_netKey_lt_iff_skeleton` 落到 zipper 任意
  两条状态路径。`zipper_chooseFirstMin_skeleton_min_filtered` 用
  `keyMin?_map_eq_of_orderIso` 把 first-min 选中网的整网键最小性搬到骨架键，
  再用 `zipper_statePaths_fullKey` 把路径键换成整网键，得到“选中网骨架键 =
  过滤状态路径最小键”；`normalizeNet_zipper_chooseFirstMin_skeleton_min` 直接
  落到真实 `normalizeNet` 输出；`normalizeNet_zipper_chooseFirstMin_full_and_skeleton_min`
  再把整网键最小性与骨架键最小性落在同一个 first-min 状态上，并保留整网长度
  等于归一化层数。该段证明为存在性/覆盖性结论，允许依赖 `Classical.choice`。
  `WSPCanonicalBestSearch` 再把 Rust `search` 的 `best` / `best_key` 更新抽成
  可执行内核：`mergeBest` 只在后到分支键严格小于当前 incumbent 时替换，相等
  保留 incumbent；`foldBest` 用 `foldr` 让较早分支在并列时胜出；
  `chooseFirstMinState?_singleton_cons` 把 `chooseFirstMinState?` 在单键路径表上
  的一次选择写成 `mergeBest`，`foldBest_eq_chooseFirstMin` 证整个折叠等于
  `chooseFirstMinState?` 在单键路径表上的结果；`foldBest_key_eq_keyMin` /
  `foldBest_key_lowerBound` / `foldBest_mem` 把折叠结果的键接到 `keyMin?`。
  在这一内核上定义 `searchBest`：叶子返回 `finish s`，内部节点对每个候选递归后
  把本层分支键拼到子搜索最小键前，再用 `foldBest` 合并；
  `keyMin?_map_append_same_left` 把层键前缀提到 `keyMin?` 外，
  `keyMin?_flatMap_eq_filterMap` 把整棵子树最小键拆成各分支最小键，
  `searchBest_key_eq_keyMin` 归纳证明 `searchBest` 的键等于全部 `statePathsFrom`
  整键表的最小值。`mergeBest_assoc` / `foldBest_append` 给出 incumbent 合并的
  结合律与按分支表拆分，`foldBest_map_prefix` / `foldBest_filterMap_foldBest_map`
  把同层键前缀与“先分支内折叠、再整体折叠”对齐；`flatStatePathsFrom` 把路径键
  直接拼成扁平 `List Int`，`searchBest_eq_foldBest_flat` 证 `searchBest` 正好等于
  整张扁平路径表上的 `foldBest`，`flatStatePathsFrom_eq_map_concat` 再把扁平表
  与 `statePathsFrom` 逐项 `concatKeys` 对齐，`searchBest_eq_foldBest_statePaths`
  因此把搜索返回的具体状态固定为全状态路径摊平后的 first-min 状态，
  `searchBest_mem_statePaths` 证该状态一定来自某条完整路径。
  `foldBest_state_eq_chooseFirstMin_statePaths` 把扁平 `foldBest` 的状态选择与分层
  `chooseFirstMinState?` 对齐，`searchBest_state_eq_chooseFirstMin_statePaths` 因此
  给出 `searchBest` 的状态等于全状态路径 first-min 的状态；
  `searchBest_zipper_state_eq_stateLayerPaths` 再把该状态接到逐层 kept 过滤后的
  zipper first-min，`searchBest_normalizeNet_state_eq_selected` 最终把键与
  `(pre, cur)` 状态一起落到真实 `normalizeNet` 输出。单层版本
  `foldBest_key_eq_visit_ofKeys` / `visit_ofKeys_eq_keyMin` 把 incumbent 折叠接到
  `SearchTree.visit` 的层下界剪枝。`WSPCanonicalPrunedSearch` 再把 Rust 递归入口
  的前缀早退嵌回同一 DFS：`searchBestPre` 显式携带已处理层键前缀 `pre`，叶子键为
  `pre ++ finish s`；`searchBestPre_eq_map_prefix` 证它等于 `searchBest` 结果统一
  前拼 `pre`，`searchBestPre_nil` 把空前缀退化到 `searchBest`；
  `foldl_mergeBest_eq_mergeBest_foldBest` 把按候选顺序的左折 incumbent 折叠与整体
  `foldBest` 对齐；`searchBestPruned` 带 incumbent、按 Rust DFS 顺序折叠，进入节点
  时若 `best < pre` 直接返回 `best`，否则逐候选递归；
  `searchBestPruned_eq_mergeBest` 证任意 incumbent 下剪枝结果等于
  `mergeBest best (searchBestPre n pre s)`（剪枝分支用 `KeyLt.append_right`：子树
  每个叶子都以 `pre` 为前缀），`searchBestPruned_nil_eq_searchBest` 落到空
  incumbent / 空前缀，与 `searchBest` 完全一致。`searchBestPrunedExact` 改用 Rust
  原版同长前缀比较：`prefixPruneExact pre best` 在 `pre.length ≤ best.length` 时就是
  `keyLtBool (best.take pre.length) pre`；`keyLt_of_take_lt_of_length_le` 把“同长
  前缀更小”桥到“完整键更小”，`searchBestPrunedExact_eq_mergeBest` /
  `searchBestPrunedExact_nil_eq_searchBest` 证精确剪枝同样不改变键与状态。
  `searchBestPrunedExactCount` 在同一 DFS 上旁路累加 `stats.pruned`，
  `searchBestPrunedExactCount_fst_eq` 证计数不改变结果，
  `searchBestPrunedExactCount_nil_fst_eq_searchBest` 落到 `searchBest`。
  `SearchStats` / `searchBestStats` 再把 `nodes` / `scanned` / `pruned` / `leaves`
  与 `best` 放进同一个递归：进入节点计 `nodes + 1`，前缀早退只计 `pruned + 1`，
  非早退节点把本层候选数计入 `scanned`，叶子计 `leaves + 1`；
  `searchBestStats_best_eq` 证 `best` 分量等于精确前缀剪枝结果，
  `searchBestStats_best_eq_searchBest` 落到 `searchBest`。`WithinBudget` /
  `searchBestBudgeted` 是结果级预算门：`searchBestBudgeted_some_iff` 证成功返回的
  统计就是完整统计且落在预算内，`none_iff` 证预算不足显式返回 `none`，
  `searchBestBudgeted_best_eq_searchBest` 证成功时选中结果不变。
  `WSPCanonicalCostTree` 再把**未剪枝**候选 DFS 铺成 `BudgetPair.CostTree`：
  `searchCostTree` 的内部节点扫描代价是本层候选数，叶子是完整键；
  `keys_searchCostTree` 证叶子键表等于全部扁平状态路径键统一前拼 `pre`；
  `walk_searchCostTree_some_iff` / `none_iff` 把 `BudgetPair.walk` 的逐节点扣预算
  契约落到这棵树上：成功 ⇔ 返回全部叶子键且节点、扫描预算都够，失败 ⇔ 至少一条
  不足；`keyMin?_walk_searchCostTree_nil_some` 证预算成功时返回键表的最小键等于
  `searchBest` 的键。`WSPCanonicalDedupSearch.searchBest_key_eq_dedupPaths_min` ★
  把 `seen` 去重接到同一键结论：在 `key` 单射、分支键等长、可达不变量与存活前提下，
  `searchBest` 的键等于 `dedupPathsFrom`（只走 `minBranches` 并按 `(分支键, 子状态键)`
  保留首次出现）的最小键。证明串联三条已有结论：兄弟去重不改变 `layerPathsFrom` 的
  最小键（`keyMin?_dedupPaths_eq_layerPaths_of_injective`）、过滤搜索最小键等于全路径
  最小键（`keyMin?_layerPaths_eq_keyMin?_paths`）、`searchBest` 键等于全路径最小键
  （`searchBest_key_eq_keyMin` + `statePathsFrom_keys`）。同一模块的带状态版本
  `dedupStatePathsFrom` 与 `dedupPathsFrom` 同一条遍历，`dedupStatePathsFrom_keys`
  证键投影，`dedupStatePathsFrom_subset_stateLayerPaths` 证仍是过滤状态路径，
  `keyMin?_dedupStatePaths_eq_stateLayerPaths` 证最小键不变，
  `chooseFirstMinState?_dedupStatePaths_state_eq` ★ 在 `fullKey` 把路径键与最终状态
  对齐并单射时证 first-min **具体状态**相同。另加 sibling-local 接口
  `exists_dedupPath_value_eq_local` / `keyMin?_dedupPaths_eq_layerPaths_local`，
  把同余前提缩到同一节点的两个分支，避免要求 `netKey` 在不同 `pre / cur` 切分间
  全局单射；`_inv` 版本把它穿过可达不变量。zipper 实例由
  `zipper_sibling_fullKey_inj`（兄弟共享 `pre`，整网键相等 ⇒ 子状态相等）接上，
  `chooseFirstMinState?_dedupStatePaths_zipper_state_eq` 证去重与过滤 first-min
  状态相同，`searchBest_state_eq_dedupStatePaths_zipper` 再把 `searchBest` 的
  具体状态接到 `seen` 去重后的 first-min 状态；
  `searchBest_dedup_normalizeNet_state_eq_selected` 进一步在栈形输入上把这条状态
  接到 `normalizeNet L` 的选中网。预算侧同模块新增
  `keys_keyCostTree_state`：`keyCostTree` 的叶子键表与 `dedupStatePathsFrom` 的
  拼接键表逐项对齐；`walk_keyCostTree_state` 把 `walk` 成功返回的键表落到该状态
  路径表，`walk_keyCostTree_state_firstMin` 证键表最小键就是 first-min 状态的
  拼接键，`walk_zipper_state_eq_searchBest` 证该状态与 `searchBest` 的选中状态
  相同，`normalizeNet_walk_state_eq_selected` 最终落到 `normalizeNet L` 的选中网。
  这把预算截断从“键”推进到“具体 `(pre, cur)` 状态”。边界：保守版 `best < pre` 可能比
  Rust 多剪；精确版在键长不短于前缀的形状不变量下与 Rust 的
  `prefix > best_key[..prefix.len()]` 一致。`stats.nodes` / `stats.scanned` 已进统计
  结构；`searchCostTree` 已提供未剪枝树的逐节点早退；`WSPCanonicalFuelSearch` 的
  `searchBestFuel` 把前缀剪枝形状依赖 incumbent 的递归写成 fuel 解释器，
  `searchBestFuel_some_stats` / `_some_used` 证成功时统计量与剩余预算精确；
  `searchBestFuel_mono` / `searchBestBounded_mono` 证两条预算只增不减时成功结果与
  剩余预算不变；`searchBestFuel_some_of_within` / `searchBestFuel_some_within` 给出
  逐节点的“预算够 ⇔ 成功”，根调用上由 `searchBestBounded_some_iff_within` /
  `searchBestBounded_none_iff_within` 写成完整双向契约；失败侧的显式触发由
  `searchBestFuel_none_of_node_exhausted` / `searchBestFuel_succ_none_of_scan_exhausted`
  / `searchBestBounded_none_of_nodes_zero` 覆盖。`seen` 去重已在键与具体状态两层闭合，
  但尚未与 fuel 递归合成单一解释器；`filtered/deduped/bounded` 计数仍未进同一 `SearchStats`。
  需要说明模型边界：`searchBestFuel` 走的是**未做层内过滤/去重的原始候选树**，`step s`
  就是全部候选，因此扫描扣费 `(step s).length` 与 Rust 非剪枝节点的 `layer_all` 一致，
  并不少算。过滤/去重后的精确扫描成本与逐节点预算由 `keyCostTree` + `BudgetPair.walk`
  建模（`walk_keyCostTree_contract` / `none_iff` / `min`）。真正缺的是把 incumbent
  前缀剪枝与过滤/去重合成同一个解释器，需要一个同时带 `all`（计扫描）与 `kept`
  （递归子节点）的两列表递归。`WSPCanonicalCostSearch` 已把这条递归落地：
  `searchBestCost all kept finish` 在入口扣节点预算、剪枝命中不带扫描、非剪枝节点
  按 `(all s).length` 扣扫描并只折 `kept s`；`searchBestStatsCost` / `foldStatsCost`
  是同形统计，`searchBestCost_some_stats` 证成功时统计量完全一致。失败侧已有
  `searchBestCost_none_of_node_exhausted` /
  `searchBestCost_succ_none_of_scan_exhausted` /
  `searchBestBoundedCost_none_of_nodes_zero` 三个显式触发。剩余预算等式由
  `searchBestCost_some_used` 闭合（成功时剩余预算 = 初始预算 + 已消耗统计量）；
  `searchBestCost_mono` 证两条 cap 只增不减时结果不变；`fold_some_of_within_aux` /
  `searchBestCost_some_of_within` 证两条预算覆盖 `searchBestStatsCost` 时必成功；
  `searchBestCost_some_le_caps` 证成功返回的剩余预算不超过 cap；根调用上
  `searchBestBoundedCost_some_iff_within` / `searchBestBoundedCost_none_iff_not_within`
  给出“成功 ⇔ 两条预算覆盖统计量、失败 ⇔ 至少一条不足”的完整双向契约。
  `WSPCanonicalCostZipper` 再把两列表实例化到真实 zipper：
  `zipperKept s = dedupBranches zipperFullKey (minBranches layerZipperStep s)`，
  `all = layerZipperStep`；`statePathsFrom_zipperKept_eq_dedupStatePathsFrom` 证
  两条状态路径表逐项相等，`searchBest_zipperKept_state_eq_searchBest` 与
  `searchBestBoundedCost_zipper_some_state_eq_searchBest` 把预算返回的 `best` 具体
  状态接到原始 `searchBest` 的选中状态；`searchBest_zipperKept_some_of_live` 从
  `Live layerZipperStep` 补出去重树搜索成功，因此后一条不需要显式存在性前提。
  `searchBestBoundedCost_normalizeNet_some_state_eq_selected` 再把预算成功返回的
  具体状态落到 `normalizeNet L` 的 first-min 选中网。
  `Nat.div_lt_of_lt_mul` / `List.nodup_range` 两条 core 引理带 `Classical.choice`，
  已换成本地 choice-free 的 `div_lt_of_lt_mul` / `range_nodup`；兄弟去重已由同文件
  §7 覆盖
  （`dedupBySub` 按子树键保留首次出现，`mem_flatMap_dedupBySub` 给出可达键集合
  相等，`dedupBySub_lower_bound` 两个方向给出下界不变，前提只有“子树键是状态的
  函数”）；节点预算的契约由 `WSPBudget.walk_contract` 覆盖（抽象树 + 逐节点 fuel：
  成功 ⇔ 燃料够，且返回值恰为全部叶子键，`walk_short_fails` 排除“半途而废”）；两条
  预算的联合契约由 `WSPBudgetPair.walk_contract` 覆盖（内部节点带本层候选数当扫描代价、
  叶子零代价，`walk_bounds` 给出成功自带的两条预算证书，`walk_complete` 给出两够必成功，
  返回值仍是全部叶子键）；Rust 锚点 `bounded_success_returns_the_unbounded_result`
  用无界搜索实测的 `nodes` / `scanned` 当预算，断言成功结果逐位相同、少一格必报错；
  首行预筛
  不再是缺口（`first_row_filter_excludes_candidate`），层内下界也补上
  （`IsLayerLowerBound` + `layer_lower_bound_excludes_candidate` /
  `..._full_key`：`best` 严格小于下界时整层候选都更大、整棵子树可剪，
  `exists_layer_lower_bound` 说明 `min_layer_key` 的 argmin 满足前提）；
  模型仍未覆盖“某个具体 `Net` 的层候选数如何对应到节点代价”——那是 Rust 的
  `layer_choices` 构造，由上述锚点测试盯着。
  Rust 侧 `from_accepts_is_well_formed` 与
  `generic_dfa_cell_matches_run` 只是抽样夹具，后者覆盖一台手写 4 状态 DFA 的接受与
  每步 one-hot 轨迹；`WSPLogicCellRefine.lean` 另给同一台 4 状态 DFA 的固定权重锚点：
  `genericCellWeights` 用 `decide` 证出 `compileCell` 的 176 个
  `(rows, cols, 行主序权重, 偏置)` 整数，Rust `wsp_weights.rs` 断言同一串。
  这把“同构造”抬成“固定夹具逐位相等”，但仍不是 Lean 模型 = Rust `compile_cell`
  的任意 DFA/任意 `max_len` refinement；
  三值一般 DFA 的 `False` 非自环情形有单步负结果 `nonSelfFalseDfa_unknown_ne`
  与任意 `n > 0` 的整串族 `nonSelfFalseDfa_unknown_run_ne`（3 步
  `nonSelfFalseDfa_unknown_run3_ne` 是特例）；任何「已实现」都不成立；
  cell 侧的**无条件**任意长度/接受仍未证；展开式 `compile` 的通用 L-C/L-D
  已在模型层证出，但上面这条 Rust 权重级缺口仍在。
- 三值网络能否在 M0 的三个算法上都抽出小自动机**通用未验证**；§2.2 组的读数是在 f32 RNN 上。
  四个小锚点（`at_least_two_ones`、2-bit XOR、`compile(parity,3)`、`compile(mod3,3)`）
  已有 Lean 锚点；另有 `compile_cell` 的 3 步串行锚点，但“三值前馈网的可提取性没有直接证据”仍适用于
  一般网络与一般算法。
- 「穷尽干预」的规模上界未算：干预对数是状态数 × 样本数，M0 规模内可行，放大后未知。
- 最小 DFA 的唯一性（Myhill–Nerode）不等于人类可读性；把状态翻译成变量名这一步没有判据，
  目前只能人工命名后由干预验证。
- opaque serial depth 的方法是为 Transformer 设计的，搬到三值前馈/循环网上是否直接可用未验证。
- 论文核实程度：§2.1/2.3/2.4 大部分取过 abs 页；§2.2 多为检索页标题，落地前应逐篇取 PDF 校。

## 附录：复算指针

带行号的指针写进正文会被行号漂移拖着走，这里只给一次性复算命令：

```bash
sed -n '104p' crates/trit-wspace/src/oracle.rs   # pub fn boolean
sed -n '293p' crates/trit-wspace/src/oracle.rs   # pub fn exact
sed -n '446p' crates/trit-wspace/src/net.rs      # pub fn forward
grep -rn trace crates/trit-wspace/src            # 应为 0 命中（轨迹层缺口）
```



