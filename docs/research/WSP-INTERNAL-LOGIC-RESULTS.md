# WSP 内部逻辑读取：M0 读数

> 状态：**已跑通**（M0，`benchmarks/wsp-internal-logic/README.md`）：`DIFF=0` 成立；
> 但论文验收里的“状态数最小”**未满足**——工具报的 7 是前缀树 + `DEAD` 的构造读数，
> 不是 Myhill–Nerode 最小 DFA。设计见 [WSP-INTERNAL-LOGIC.md](WSP-INTERNAL-LOGIC.md)。
> 域声明：`max_len = 3`、字母表 `{0,1}`、词表 15 条。**域外不主张任何等价性。**

## 1. 一句话

三值前馈网络 → 穷举判决 → 前缀树 → Moore 最小化 → 前缀树 DFA，与参考语言的前缀树 DFA
逐串对拍：`diff = 0 / 0`，两边都报 7 个状态（这是同构造前缀树的相对读数，不是最小性）。

## 2. 案例

`at_least_two_ones`：语言「串里至少 2 个 1」，长度 `0..=3`。

网络吃 2 维/位置的编码（3 位 ⇒ 6 维输入；`0 → (Zero, Neg)`、`1 → (Pos, Neg)`、
填充 → `(Zero, Pos)`）：

- 层 1：`is_one` 每位复制两份（6 个单元）+ 3 个常量单元（bias `+1`）；
- 层 2：前 6 项 `+1`、后 3 项 `−1` ⇒ `sign(2·#1 − 3)`。

填充位的 `is_one = Zero` 不贡献，所以判决与串长无关。

## 3. 读数

```text
case=at_least_two_ones max_len=3 words=15 accepted=5
  dfa states: net=7 ref=7
  diff: net_vs_dfa=0 dfa_vs_ref=0
  PASS
cargo test --release → 28 passed（当前；早期为 4 条）
```

行为表（15 条）：

| 串 | #1 | 判决 |
|---|---|---|
| （空） | 0 | 拒绝 |
| `0`、`1` | 0、1 | 拒绝 |
| `00`、`01`、`10` | 0、1、1 | 拒绝 |
| `11` | 2 | 接受 |
| `000`、`001`、`010`、`100` | 0、1、1、1 | 拒绝 |
| `011`、`101`、`110` | 2、2、2 | 接受 |
| `111` | 3 | 接受 |

接受共 5 条，与程序读数一致。

## 4. 为什么工具报 7 个状态（更正：不是最小性）

> 更正（2026-12-08）：**7 不是标准 DFA 意义下的最小状态数**。`lean/TritFormal/WSPLogic.lean`
> 给出三状态 DFA（状态 `0/1/≥2`），并在同一声明域（长度 ≤ 3 的 15 个串）上证明它接受同一语言，
> 同时证明 `at_least_two_ones` 网络与这个三状态 DFA 逐串相等。

7 是 `dfa::from_accepts` 的**前缀树 + `DEAD`** 自动机的 Moore 最小化读数：长度 3 的前缀
在域外还能走 `DEAD`，这些域外转移也参与划分细化，于是同计数、不同剩余长度的前缀被拆开。
它回答的是“这棵前缀树按全转移最小化后有几个状态”，不是“这个有限语言的最小 DFA 有几个状态”。

因此本页的 `states_net=7 / states_ref=7` 只能读作“两棵同构造前缀树的相对状态数一致”；
`dfa_vs_ref` 的逐串相等仍然成立，但“最小性”这一列要改成**构造相对状态数**。若要保留最小性
判据，参考侧应换成不把域外转移算进去的 DFA，或直接使用三状态见证。

## 5. 判据对照

| 判据（设计文档 §6） | 结果 |
|---|---|
| 提取 DFA 与网络逐串相等（`DIFF=0`） | 0 |
| 提取 DFA 与参考语言逐串相等 | 0 |
| 前缀树构造的相对状态数一致（**不是最小性**） | 7 = 7 |
| 状态数最小（Myhill–Nerode，设计 §6） | **未满足**：当前工具报 7；三状态 DFA 只是存在性见证，不是通用最小化器 |
| 三状态 DFA 与语言在声明域上一致（Lean `atLeastTwoOnes_dfa_eq_lang`） | 通过 |
| 三状态 DFA 与网络在声明域上逐串相等（Lean `atLeastTwoOnes_net_eq_dfa`） | 通过 |
| 层 1 的 9 个单元 × 三值干预后，尾部 = 显式 `programPre`（Lean `atLeastTwoOnes_tailPre_eq_program`） | 通过（单案例/单层） |
| 第二案例 2-bit XOR：L-C、hidden→state、2 单元 × 三值干预 | 通过（`WSPLogicXor.lean`） |
| benchmark 编译网络 `compile(parity,3)` / `compile(mod3,3)`：L-C、状态轨迹、承重干预 | 通过（`WSPLogicCompile.lean`，固定 `max_len=3`） |
| `compile_cell` 串行执行：单步转移、3 步轨迹、接受 | 通过（`WSPLogicCell.lean`，固定 `max_len=3` 的接受；任意长度见下） |
| 任意合法 3 符号序列的 cell 轨迹 | 通过（`runCellVals_eq` / `*Cell_run_any`） |
| 实际 `encode3` 串的任意长度轨迹（`parity` / `mod3`） | 通过（`WSPLogicCellWords.lean`，`*Cell_trace_any`，`w`/`n` 任意） |
| 实际接受：任意三值串、任意 `n+1` 步 = 显式 DFA 的 `run` | 通过（`WSPLogicCellAccept.lean`，`*Cell_accept_any`；两 DFA 的 `False` 分支自环，`Unknown` 等价） |
| 反例：`False` 分支非自环的 DFA 上 `Unknown` 与 End 不等价 | 通过（`nonSelfFalseDfa_unknown_ne` 单步、`nonSelfFalseDfa_unknown_run3_ne` 3 步、`nonSelfFalseDfa_unknown_run_ne` 任意 `n > 0` 整串，接受相反） |
| 结构条件：`False` 分支自环 ⇒ 三值 `step` 与三符号 `step3` 同转移 | 通过（`step_eq_step3_of_selfFalse` / `lastStep_symbolsOf_stateOf_selfFalse`，parity/mod3 为实例） |
| 任意 DFA 的 `compile_cell` 单步 | 通过（`WSPLogicCellAny.lean`，`cell_step_any`，choice-free） |
| 任意 DFA 的任意长度轨迹（状态数非空 + 状态闭合；初始状态固定 0） | 通过（`runCellSymbols_any` / `runCellTrace_any`，choice-free；闭合前提不可省） |
| cell 轨迹可切分（L-D） | 通过（`stepVals_append` / `runCellSymbols_append`；后缀从前缀末状态继续） |
| cell 轨迹长度与编码（L-D） | 通过（`runCellTrace_length` = `maxLen`；`runCellSymbols_length` / `stepVals_length` / `runCellVals_length` = 符号数；`stateBits_inj` 证界内不同状态的 one-hot 不同） |
| 中间状态干预（L-D） | 通过（`runCellSymbols_intervene`；重置为任意 `q` 的 one-hot 后，后缀 = 从 `q` 出发的 DFA 状态序列） |
| 任意 DFA 的实际接受（至少 1 步；`d.start = 0`；二值输入无需 `hstep`，三值需 `hstep` 或 `False` 自环） | 通过（`runCellAccept_any_binary` / `runCellAccept_any` / `runCellAccept_any_selfFalse`，choice-free；仍需状态数非空 + 状态闭合） |
| 状态闭合良构性 `Dfa.WF`：起始状态界内 + 每个状态两个转移目标界内 | 通过（`Dfa.WF` / `Dfa.step3_lt_of_wf`；`delta` 越界默认自环） |
| 既有夹具确实良构 | 通过（`parityDfa_wf` / `mod3Dfa_wf`） |
| `Dfa.WF` 的来源：`dfa.rs::from_accepts` 前缀树模型 | 通过（`prefixDfa_wf` / `fromAccepts_wf`；`prefixDfa_delta_bound`；choice-free；模型级，不是 Rust refinement） |
| `from_accepts` 的表读数与整串 `run` 精确性 | 通过（`prefixDfa_delta_getD`；`prefixDfa_accept_getD` / `fromAccepts_accept`；`fromAccepts_step_eq` / `fromAccepts_foldl_eq` / `fromAccepts_run_eq` 在声明域 `allWords maxLen` 上给出 `run w = accepts w`；`idxOf_lt_length_of_mem` 避开 `Classical.choice`；仍不是 Rust `HashMap` 源码级 refinement） |
| 声明域 L-C 存在形式 | 通过（`fromAccepts_program_exists`：任意接受谓词，存在良构显式 DFA 程序 `P`，在 `allWords maxLen` 上逐串相等） |
| cell 侧 L-C 存在形式 | 通过（`cell_LC_program_exists`：任意良构 DFA、任意 `max_len`（含 `0`）、任意二值输入，同一个 `P = { d with start := 0 }` 满足 `runCellAccept d w m = P.run (w.take m)`） |
| cell 侧 L-C 三值版 | 通过（`cell_LC_program_exists_selfFalse` 在 `delta[q][0] = q` 下覆盖含 `Unknown` 的任意输入；`cell_LC_program_exists_hstep` 用显式 `hstep` 覆盖一般三值情形） |
| 声明域外不能外推 | **否**：`fromAccepts_run_outside_counterexample`，`maxLen=0`、`[True]` 落 `dead`，`run` 与 `acceptsAll` 相反 |
| 固定 4 状态 DFA 的 `compile_cell` 权重逐位锚点 | 通过（`WSPLogicCellRefine.genericCellWeights`；176 个 `(rows, cols, 权重, 偏置)` 整数；Rust `wsp_weights.rs` 断言同一串） |
| 良构版接受桥：`Dfa.WF` 消掉 `hstart`/`hcl`，另需 `d.start = 0` | 通过（`runCellAccept_any_binary_wf` 二值无需 `hstep`；`runCellAccept_any_selfFalse_wf` 覆盖 `Unknown`；`runCellAccept_any_wf` 需 `hstep`） |
| 起点归一化接受桥 | 通过（`runCellAccept_any_binary_wf_normalized` / `runCellAccept_any_wf_normalized` / `runCellAccept_any_selfFalse_wf_normalized`：任意良构 `d` 的 cell 接受 = `{ d with start := 0 }.run (w.take (n+1))`；`Dfa.wf_setStart0` 保持良构） |
| 0 步 cell 接受等价 | 通过（`runCellAccept_zero` 读 `stateBits d.accept.length 0`；`runCellAccept_zero_eq_run` 在 `Dfa.WF` + `d.start = 0` 下等于 `d.run (w.take 0)`；`runCellAccept_zero_normalized` 对任意状态数非空 `d` 改接 `{ d with start := 0 }.run`；`acceptingStartDfa_zero` 是具体例） |
| cell 侧接受不读 `d.start` | 通过（`runCellAccept_start_irrel`：只依赖状态数、接受表与 delta；改变 `d.start` 不改变读数，对应 Rust 忽略 `Dfa.start`） |
| 任意良构 DFA / 任意 `max_len` 的展开式 `compile` 整网 L-C | 通过（模型层；实现层 `max_len=0` 见下方负结果。`WSPLogicCompileAny.lean`：`compile_layers_eq` 拆层表；`compileInit_act` / `compileAnd_act` / `compileOr_act` / `compileOut_act` 逐层保持 `compileLane`；`compile_steps_lane` 给任意 `n ≤ max_len` 的前缀状态；`compile_forward_eq` / `compile_run_eq` 给整网输出；`compile_LC_program_exists` 给声明域 `allWords maxLen` 上的显式程序 `P`；全部 `[propext, Quot.sound]`，无 `Classical.choice`、无 `sorry`） |
| 展开式 `compile` 的 L-D：前缀可读、后缀可干预/可承重 | 通过（`compile_steps_lane_read` 读任意前缀 lane；`compile_suffix_lane` 切出第 `start` 步后的剩余层；`compile_suffix_forward` 在 `start ≤ max_len` 处重置为任意 `q < k` 后，剩余输出 = 显式 `runFrom q` 在剩余串上的判决） |
| `compile` 的长度边界 | **负结果**：`compile_ignores_suffix`，`max_len ≤ w.length` 时 `compileRun d maxLen (w ++ extra) = compileRun d maxLen w`；只读前 `max_len` 个符号，不是任意长度 DFA |
| Rust `compile` ↔ Lean `compile` 的权重级逐实例差分 | 通过（`scripts/wsp_compile_refine.py`：全部 1/2 状态 DFA × `max_len 1..=3` 有界穷举 + 固定种子 3..8 状态随机 DFA，550 个 DFA×`max_len`、703818 个整数逐位一致；`--negative` 自测能捕获篡改；`--corpus` 可对任意自备 DFA 语料复跑；**不是**任意 DFA 的源码级 refinement 定理） |
| `max_len=0` 的模型/实现分界 | **负结果**：`compile_zero_init_cols`，Lean `max_len=0` 仍构造 0 列层；Rust `compile` 因 `Layer::new` 拒绝零列返回 `Err`，所以 Rust 侧权重检查从 `max_len=1` 起 |
| cell ↔ 展开式 `compile` 的固定桥 | 3 步与 4 步通过（`*Cell_trace_eq_compile` / `*Cell_trace_eq_compile4`）；任意长度未证 |
| 展开式层读数：`Layer.act` 逐行化到 `preAct` | 通过（`WSPLogicCompileReadout.lean`，工具，非桥本身） |
| 符号计数：只在支撑集上非零的和 | 通过（`sum_range_support`；已用于 AND / OR / out 三层的逐行点积和，均带 `Nodup` 与越界前提） |
| 3 步 cell 轨迹与展开式 `compile` 同步 | 通过（`*Cell_trace_eq_compile`，固定 `max_len=3`） |
| hidden 对输入是单射 | **否**：15 串只有 8 类（Lean `atLeastTwoOnes_hidden_not_injective`） |
| 前缀树 Moore 最小化幂等（不是标准最小性判据） | 通过 |
| 参考 DFA 与语言定义逐串一致 | 通过 |

## 6. 复算

```bash
cd benchmarks/wsp-internal-logic
cargo run --release
cargo test --release
```


## 8. M0d：轨迹层读数（后加）

`--trace` 打印逐串轨迹（层 1 激活、输出层 pre-activation、输出、DFA 状态）。摘要：

```text
trace: hidden_classes=8 hidden_to_out_conflicts=0 hidden_to_state_conflicts=4 max_variants=4
```

| 读数 | 值 | 含义 |
|---|---|---|
| `hidden_classes` | 8 | 15 个串只产生 8 种不同的层 1 激活 |
| `hidden_to_out_conflicts` | **0** | 同一层 1 激活一定给同一输出 ⇒ 层 1 是信息瓶颈（causal sufficiency） |
| `hidden_to_state_conflicts` | 4（仅对 7 状态前缀树） | 4 种层 1 激活各自对应多个 7 状态 DFA 状态；对三状态 DFA 为 0（Lean `atLeastTwoOnes_hidden_determines_state`） |
| `max_variants` | 4 | 同一 7 状态 DFA 状态最多对应 4 种层 1 激活 |

**第一个 0 是判据（不成立就是 FAIL）；第二个 4 只对 7 状态前缀树 DFA 成立，对三状态 DFA 是 0：**

- 层 1 只取 `is_one` 位，不编码「串长 / 结束」；而 **7 状态前缀树 DFA** 的状态含「剩余可扩展长度」，
  这是域外 `DEAD` 转移参与划分造成的。
  例：`hidden=[0,0,0,0,0,0,1,1,1]` 同时对应 `""`（q0）、`"0"`（q1）、`"00"`/`"000"`（q3）。
- 但对**三状态** DFA（`0/1/≥2`），层 1 前激活**决定**状态：同一 `hidden` 不会落到两个状态；
  Lean 的 `atLeastTwoOnes_hidden_determines_state` 在声明域上证明了这一点。因此
  `hidden_to_state_conflicts=4` 只能读作「对 7 状态前缀树 DFA 的冲突数」，不是「DFA 状态 ≠ 内部状态」。
- 这条更正确的结果也修正了一个读法错误：要读思考链，应该读 `hidden` 轨迹；7 状态里的「长度」是
  域截断的人为信息，不是模型在数长度。

### 8.1 一个具体的错读例子

若只报 7 状态前缀树 DFA，会看到 `""`→q0、`"0"`→q1、`"00"`→q3、`"000"`→q3，很容易得出
「网络在跟踪长度」的结论。但看 `hidden` 就知道：这四个串的层 1 激活**完全相同**，
网络根本没在数长度——长度信息只存在于我们的域声明里。三状态 DFA 会把 `""`/`"0"` 分成
`q0`/`q1`、把 `"00"`/`"000"` 合到 `q2`，同一 `hidden` 仍映射到同一状态；
`atLeastTwoOnes_hidden_determines_state` 就是这条。

### 8.2 Lean 干预锚点（2026-12-08）

`lean/TritFormal/WSPLogic.lean` 把 `intervene` 的单案例语义抬进模型：

- `hiddenOf` 保存层 1 的 9 个激活，`replaceAt` 把任意一个单元替换成 `False/Unknown/True`，
  `tailOut` 只跑层 2 重算；
- `atLeastTwoOnes_tailPre_eq_program`：层 1 的 **9 个位置 × 三值**替换后，尾部真实前激活
  都等于显式 `programPre`（前 6 项 `+1`、后 3 项 `−1`）；
- `atLeastTwoOnes_intervention_output`：输出 = `sign(programPre)`；
- `atLeastTwoOnes_unit0_load_bearing`：`[True,True]` 的单元 0 从 `+1` 改成 `−1`，
  输出从接受翻成拒绝；这是一个具体承重单元；
- `atLeastTwoOnes_interchange`：整条 hidden 交换，输出只由源串的显式程序决定；
- `atLeastTwoOnes_hidden_not_injective`：`[]` 与 `[False]` 共享同一 hidden；15 个串只有
  8 类，L-D 是商映射，不能逐串恢复输入。

边界：只覆盖 `at_least_two_ones` 的层 1、单层尾部、声明域；没有一般网络/任意层的干预语义，
也没有“状态 → 人类可读变量名”的映射。所以这是 L-D 的第一个**可复算锚点**，不是 L-D 的
通用证明。

### 8.3 第二案例：2-bit XOR（`WSPLogicXor`）

为避免结论只对 `at_least_two_ones` 的 9 单元/15 串形状成立，新增独立夹具
`lean/TritFormal/WSPLogicXor.lean`：

- `xorNet` 来自 `WSP.lean` / `program_xor.rs`，是 **2-bit parity**；它是独立手写网络，
  不是 benchmark 的编译 parity 网络。benchmark 的 `compile(parity,3)` / `compile(mod3,3)`
  已由 `WSPLogicCompile` 单独覆盖（§8.4）。
- L-C：`xor_net_eq_dfa` / `xor_net_eq_lang`，2 状态 DFA（偶/奇个 1），四个布尔输入。
- L-D：`xor_hidden_determines_state` / `xor_layer0_determines_state`，2 个 hidden 单元
  决定 2 状态；`xor_tailPre_eq_program` 覆盖 **2 个单元 × 三值**替换；
  `xor_unit0_load_bearing` 给出具体翻转。
- 负结果：`xor_hidden_not_injective`：`(True,False)` 与 `(False,True)` 共享同一 hidden，
  4 个输入只有 3 类。

这证明方法不依赖第一个夹具的具体形状，但仍是 2-bit、单层；一般网络/任意层未证。

### 8.4 benchmark 编译网络：`compile(parity,3)` / `compile(mod3,3)`

`lean/TritFormal/WSPLogicCompile.lean` 把 `src/compile.rs::compile` 照进 Lean：每步
AND/OR、3 符号 one-hot、End 自环、OR 常量补扇入都与源码同构造；`parityNet3` /
`mod3Net3` 是 `compile dfa 3` 的直接求值，不是另画网络。

- L-C：`parityNet3_eq_dfa` / `mod3Net3_eq_dfa` ★ 在 15 个串上 = 显式 `parityDfa` /
  `mod3Dfa` 的判决；`parityNet3_eq_lang` / `mod3Net3_eq_lang` 再接到参考语言
  （偶数个 1 / 1 的个数模 3 为 0）。`parityNet3_shape` / `mod3Net3_shape` 钉住
  `13×9,17×13,…` 与 `14×9,20×14,…`；Rust 侧
  `compile_three_shapes_match_lean_model` 用真实 `compile` 网络断言同一组形状。
- L-D：`parityNet3_state_trace` / `mod3Net3_state_trace` ★ 证每步 OR 层前 2/3 个状态位
  = DFA 走完该步后的 one-hot；`parityNet3_intervention_flips` /
  `mod3Net3_intervention_flips` 在最后一步 OR 层改状态位，输出翻转。
- 边界：本模块只覆盖两条固定夹具与 `max_len=3`；任意良构 DFA / 任意 `max_len` 的
  展开式 `compile` 由 §8.4.1 覆盖。仍**未证** Lean 模型 = Rust `compile` 的权重级
  refinement（Rust 侧只有固定夹具形状/权重锚点与 `from_accepts` 抽样）。
  这是“benchmark 编译 parity 已做”的准确口径，不是编译器通用正确性。

### 8.4.1 任意 DFA / 任意 `max_len` 的展开式 `compile`

`lean/TritFormal/WSPLogicCompileAny.lean` 把 `WSPLogicCompile` 的固定夹具推广到任意
良构 DFA 和任意 `max_len`，不再依赖 `parity` / `mod3`。

- 层表分解：`compile_layers_eq` 证明 `(compile d maxLen).layers =
  compileInit :: (每步 [compileAnd, compileOr]) ++ [compileOut]`，为“前 `n` 步”和
  “从第 `start` 步起”提供 `forwardLayers_append` 切分。
- 逐层不变式：`compileLane d maxLen q w = stateBits k q ++ encode3 w maxLen ++ 常量真`。
  `compileInit_act` 从输入读出 `d.start` 的 one-hot；`compileAnd_act` 做状态/符号 AND；
  `compileOr_act` 按 `delta` 推进；`compileOut_act` 输出接受真值。四类层都按状态段/
  输入直通段/常量段三支求和，`#print axioms` 均为 `[propext, Quot.sound]`。
- 整网 L-C：`compile_steps_lane` 给任意 `n ≤ max_len` 的前缀状态；
  `compile_forward_eq` 证 `Net.forward (compile d maxLen) (encode3 w maxLen) =
  [if d.run (w.take maxLen) then .True else .False]`；`compile_run_eq` 折成布尔读数；
  `compile_LC_program_exists` 取 `P = fromAccepts maxLen (fun u => d.run u)`，
  在声明域 `allWords maxLen` 上给出显式程序存在性。
- 整网 L-D：`compile_steps_lane_read` 可读任意前缀 lane；`compile_suffix_lane` 切出
  `start` 后的剩余层；`compile_suffix_forward` 允许在 `start` 处重置为任意 `q < k`，
  剩余层输出 = 显式 `runFrom q ((w.drop start).take (max_len - start))` 的判决，
  即可干预、可承重。
- 负结果（长度边界）：`compile_ignores_suffix`，`max_len ≤ w.length` 时追加任意后缀
  不改变 `compileRun`；`compile` 只读前 `max_len` 个符号，不是任意长度 DFA。
  另一个分界是 `compile_zero_init_cols`：Lean 在 `max_len=0` 仍构造 0 列层，
  Rust `Layer::new` 拒绝零列，`compile.rs::compile` 返回 `Err`，所以 Rust 权重检查
  从 `max_len=1` 起。
- 权重级逐实例差分：`scripts/wsp_compile_refine.py` 对全部 1/2 状态 DFA ×
  `max_len 1..=3`（有界穷举）加固定种子 3..8 状态随机 DFA，调用真实
  `compile.rs::compile` 与 Lean `compile`，550 个 DFA×`max_len`、703818 个整数
  逐位一致；`--negative` 自测能捕获篡改，`--corpus` 可对任意自备 DFA 语料复跑。
  它是可复算锚点，不是“任意 DFA 的源码级 refinement 定理”。
- 仍未证：Rust `compile.rs::compile` 对任意 DFA 的权重输出 = Lean `compile` 的
  refinement 定理；上述差分只覆盖有限语料，Rust 侧另有固定 4 状态 DFA 的 176 个
  整数锚点和 `from_accepts` 抽样锚点。

### 8.5 `compile_cell` + `recurrent`：串行执行

`lean/TritFormal/WSPLogicCell.lean` 把 `src/compile.rs::compile_cell` 的 cell 与
`src/recurrent.rs::run` 的复用方式照进 Lean：输入 `[state(k), sym(3)]`，输出
`new_state(k)`，同一组 cell 权重逐符号复用。

- cell 形状：`parityCell_shape` / `mod3Cell_shape` = `(8,5),(2,8)` 与
  `(11,6),(3,11)`；Rust 侧 `compile_cell_shapes_match_lean_model` 用真实
  `compile_cell` 断言同一组形状，语义另由 benchmark `cell_loop_matches_expanded`
  与 `trace_cell` 对拍承担。
- 单步 L-C：`parityCell_step` / `mod3Cell_step` ★ 在任意 `q ∈ range k`、
  `a ∈ range 3` 上 = `Dfa.step3 q a` 的 one-hot。
- 3 步 L-D：`parityCell_trace` / `mod3Cell_trace` ★ 证 3 步串行轨迹每步
  = `dfa.stateOf (w.take (step+1))` 的 one-hot；`*Cell_accept_eq_lang` 接到参考语言；
  `parityCell_trace_eq_compile` / `mod3Cell_trace_eq_compile` 再把这 3 步轨迹
  与展开式 `compile` 同一步 OR 层输出对齐。
- 任意长度（任意合法 3 符号序列）：`runCellVals_eq` 证“单步正确 + 状态闭合 ⇒
  任意长度轨迹 = DFA 状态序列”；`parityCell_run_any` / `mod3Cell_run_any` 是两个
  实例。
- 实际 `encode3` 串（`WSPLogicCellWords`）：`encode3_eq_symbolsOf` 把逐位置编码
  拆成 `symbolsOf` 的 `symBits`，`runCellTrace_eq_symbols` 把 `runCellTrace` 的
  `encode3` 输入换成同一符号序列；`parityCell_trace_any` / `mod3Cell_trace_any`
  对任意 `w`、任意 `n` 证轨迹 = `stepVals` 的 DFA 状态 one-hot。
- L-D 轨迹结构（`WSPLogicCellAccept` / `WSPLogicCellAny`）：`stepVals_append` 与
  `runCellSymbols_append` 把状态序列/轨迹按前缀切开，后缀从前缀末状态
  `lastStep` / `runCellLast` 继续；`runCellSymbols_intervene` 进一步证：把 cell
  状态重置为任意状态 `q` 的 one-hot，前缀轨迹不变，后缀 = 从 `q` 出发的显式 DFA
  状态序列。中间状态因此是可干预、可承重的切点；仍是 `compileCell` 模型层。
- 任意 DFA 的单步（`WSPLogicCellAny`）：`cell_step_any` 对任意 `d`、`q < accept.length`、
  `a < 3` 证 `Net.forward (compileCell d) (cellInput ...) = stateBits ... (d.step3 q a)`；
  `cellL1_sum` / `cellL2_sum` 把 AND/OR 层逐行点积和算成显式符号计数，公理面
  `[propext, Quot.sound]`，无 `Classical.choice`。单步无条件；`runCellSymbols_any` /
  `runCellTrace_any` 另给任意长度轨迹，但要求状态数非空 + 每步 `step3` 状态闭合；
  初始状态固定为 0（Rust `initial_state(k)`）。在同一闭合前提下，
  `runCellAccept_any` 把 `runCellAccept d w (n+1)` 接到 `d.run (w.take (n+1))`，
  另需 `d.start = 0` 与 `hstep`（`step`/`step3` 经 `symbolValue` 一致）；
  `runCellAccept_any_binary` 在 `w` 只含 `True`/`False` 时完全去掉 `hstep`，对
  `d.start = 0` 的 DFA 二值输入成立；`runCellAccept_any_selfFalse` 用结构条件
  `delta[q][0] = q` 替代 `hstep`，覆盖 parity/mod3 与所有 `False` 分支自环的 DFA
  （含 `Unknown` 输入），同样需 `d.start = 0`。
  状态闭合已从假设抬成 `Dfa.WF`：`start` 界内 + 每个状态两个 `delta` 目标界内；
  `Dfa.step3_lt_of_wf` 直接推出任意 `Fin 3` 的 `step3` 仍界内，
  `parityDfa_wf` / `mod3Dfa_wf` 证明两个既有夹具确实良构。`Dfa.WF` 的来源也接到
  `dfa.rs::from_accepts` 的前缀树模型：`prefixDfa` / `fromAccepts` 复刻 `pre`、`dead`、
  `pre.map accepts ++ [false]` 的构造，`prefixDfa_delta_bound` 给子前缀下标与 `dead` 的界，
  `fromAccepts_wf` 证明 `from_accepts len accepts` 必良构；`prefixIndex_lt_length_succ` 是
  choice-free 的下标界，`prefixIndex_eq_idxOf_of_mem` / `prefixIndex_eq_length_of_not_mem`
  钉住命中与缺失语义。该来源是模型级，不是 Rust 源码级 refinement。同一模型还把
  接受表读数接到整串 `run`：`fromAccepts_step_eq` 给单步状态，`fromAccepts_foldl_eq`
  沿后缀归纳，`fromAccepts_run_eq` 证明声明域 `allWords maxLen` 上
  `(fromAccepts maxLen accepts).run w = accepts w`。良构版
  `runCellAccept_any_binary_wf`（二值输入，无需 `hstep`）、
  `runCellAccept_any_selfFalse_wf`（`delta[q][0] = q`，覆盖 `Unknown`）与
  `runCellAccept_any_wf`（需显式 `hstep`）已消掉 `hstart`/`hcl`，但另需
  `d.start = 0`；三者都只覆盖 `n+1` 步（至少 1 步）。0 步已补桥：`runCellAccept_zero` 读
  `stateBits d.accept.length 0`；`runCellAccept_zero_eq_run` 在 `Dfa.WF` +
  `d.start = 0` 下给出 `runCellAccept d w 0 = d.run (w.take 0)`，
  `acceptingStartDfa_zero` 是具体实例。起点归一化版
  `runCellAccept_any_binary_wf_normalized` / `runCellAccept_any_wf_normalized` /
  `runCellAccept_any_selfFalse_wf_normalized` 把目标改成
  `{ d with start := 0 }.run (w.take (n+1))`，任意良构 `d` 不再需要原
  `d.start = 0`；`Dfa.wf_setStart0` 保证归一化后仍良构。把这组桥与 0 步桥合并，
  `cell_LC_program_exists` 给出 L-C 的存在形式：任意良构 `d` 都有一个统一程序
  `P = { d with start := 0 }`，对**所有** `max_len`（含 `0`）和所有二值 `w` 满足
  `runCellAccept d w m = P.run (w.take m)`。`from_accepts` 侧对应
  `fromAccepts_program_exists`：任意接受谓词都存在良构显式 DFA 程序，在
  `allWords maxLen` 上逐串相等。三值版另把二值限制放开：
  `cell_LC_program_exists_selfFalse` 在 `delta[q][0] = q` 下覆盖含 `Unknown` 的任意
  输入；`cell_LC_program_exists_hstep` 用显式 `hstep` 覆盖一般三值情形。
- 实际接受（`WSPLogicCellAccept`）：`runCellSymbols_getD_last_snoc` 把最后一项
  还原成最后一次 `compileCell` 输出；`parityCell_accept_any` / `mod3Cell_accept_any`
  对任意三值输入（含 `Unknown`）、任意 `n+1` 步证 `runCellAccept` = 显式 DFA 的
  `run (w.take (n+1))`。这一步用的是两 DFA 的 `delta` 在 `False`/`Unknown` 上都是
  自环这一事实；一般 DFA 若 `False` 目标不是自环，`Unknown` 仍不等价。
- 边界：`parity`/`mod3` 的 `max_len=3` 已覆盖；固定 cell ↔ 展开式桥另补了 4 步
  （`*Cell_trace_eq_compile4`）；任意合法符号序列、实际 `encode3`
  串的任意长度轨迹、以及任意三值输入的任意步数接受都已证；任意 DFA 的**单步**也已证
  （`WSPLogicCellAny.cell_step_any`，choice-free），并在状态数非空 + 状态闭合前提下
  给出任意长度轨迹（`runCellSymbols_any` / `runCellTrace_any`）和实际接受桥
  （`runCellAccept_any` / `runCellAccept_any_binary` / `runCellAccept_any_selfFalse`，
  另需 `d.start = 0`）；良构版进一步用 `Dfa.WF` 消掉 `hstart`/`hcl`
  （`runCellAccept_any_binary_wf` / `runCellAccept_any_selfFalse_wf` /
  `runCellAccept_any_wf`），但仍需 `d.start = 0`，且三者都只覆盖 `n+1` 步（至少 1 步）；
  0 步已由 `runCellAccept_zero` / `runCellAccept_zero_eq_run`（`d.start = 0`）桥到
  `d.run []`；
  也没有无条件的任意长度轨迹/接受、
  任意长度的 cell 与展开式 `compile` 等价证明（只有 3/4 步固定桥），也不是 Rust
  refinement；对 `False` 分支非自环的一般 DFA，`Unknown` 输入不满足上述接受等价。
  逐行读数与支撑集计数工具
  （`WSPLogicCompileReadout`，含 `sum_range_support`）已补，任意长度的逐层不变式
  仍未成定理。


## 9. M0e：穷尽干预（承重矩阵）

`sweep` 的签名是 `(net, max_len, layer_idx, units, encode)`：手写两层网络用
`(0, 全部单元, word::encode)`，编译网络用 `(0, 状态位数, compile::encode3)`。
内部改成「改一个单元 → 用**尾部网络**（`layer_idx+1` 之后）重算输出」，
所以对任意层数成立，不再假设固定两层。

`--intervene` 对层 1 的 9 个单元逐个做「清零 / 取反」，域内 15 个串全部穷尽，不抽样：

```text
intervene: units=9 live=9 words=15
  unit 0: flips_zero=3 flips_neg=3
  unit 1: flips_zero=3 flips_neg=3
  unit 2: flips_zero=3 flips_neg=3
  unit 3: flips_zero=3 flips_neg=3
  unit 4: flips_zero=2 flips_neg=2
  unit 5: flips_zero=2 flips_neg=2
  unit 6: flips_zero=6 flips_neg=6
  unit 7: flips_zero=6 flips_neg=6
  unit 8: flips_zero=6 flips_neg=6
```

| 单元 | 角色 | 翻转数（清零 / 取反） |
|---|---|---|
| 0、1 | pos0 的 `is_one`（复制两份） | 3 / 3 |
| 2、3 | pos1 的 `is_one` | 3 / 3 |
| 4、5 | pos2 的 `is_one` | 2 / 2 |
| 6、7、8 | 常量 `Pos`（提供 `−3` 阈值） | 6 / 6 |

三条读数：

1. **9/9 承重**：没有装饰单元，每个层 1 单元至少在一个串上改变输出。
2. **常量单元承重最高**（6/15）：它们是阈值的来源，改一个就移动判决边界——
   这也是三值网络里「偏置」不能当免费参数删掉的原因。
3. **位置不对称**（3 vs 2）：pos0/pos1 的 `is_one` 在更多串上可能取 1，而 pos2 只在长度 3
   时才可能。承重率反映的是**编码结构**，不是权重大小。

判据：`live_units() > 0` 已进测试（`intervene_has_live_units`）。本案例实际 9/9，
若将来某个案例出现 `live < units`，那说明存在装饰单元，需要解释而不是忽略。



### 9.2 编译网络的状态位

编译网络的层结构是固定的：

```text
层 0        初始化（状态 one-hot + 输入副本 + 常量）
层 2+2·t    第 t 步的 OR 层（前 k 个单元 = 新状态）
层 2+2·t+1  第 t 步的 AND 层
最后一层     输出
```

所以「状态位」有了明确口径：**OR 层输出的前 `k` 个单元**。测试
`intervene_compiled_or_layer_states` 对 7 个程序 × 3 步逐层干预状态位，
每层都必须有承重单元（`live_units() > 0`，为 0 直接失败）。

注意层 0 的「状态」是**初始状态**，每个串都相同，干预它不承重是正常的——
上一版测试正是把这个当成 bug 写错了。


### 9.3 逐单元读数（编译 parity，`max_len = 3`）

```text
step 0: live=2/2   state 0 flips=9   state 1 flips=6
step 1: live=2/2   state 0 flips=11  state 1 flips=4
step 2: live=1/2   state 0 flips=15  state 1 flips=0
```

最后一步的 `state 1` **完全不承重**（0 次翻转）：它算出来了，但判决只看 `state 0`
（parity 的接受状态）。这不是装饰单元——它在该步的计算里是必要的中间量，
只是没被最终判决消费。这正是「逐单元读数」与「live > 0」两种口径的差别。

## 10. M0f：Tracr 反向闭环（变长域）

`src/compile.rs` 把 DFA 编译成展开式三值前馈网：每个时间步 2 层（AND 项 + OR 状态），
状态 one-hot 取 `{Neg, Pos}`，输入每位置 3 维 one-hot（`0 / 1 / End`）。

**End 冻结**：字母表扩成 `{0, 1, End}`，`End` 一律自环（`δ(q, End) = q`），
所以「读完就冻结」不需要 running 标志——这是变长串能进定长前馈网的关键。

测试 `compile_then_decompile` 对 6 个程序走完整闭环（变长域，`max_len = 3`）：

```text
parity / mod3 / paren / four_sources / ends_with_1 / contains_01
  → compile（展开 3 步 + End 自环）
  → 提取器（前缀树 + Moore 最小化）
  → 状态数 / 转移表 / 接受集 逐项相等
```

三项全等才算恢复；当前 `cargo test --release` 共 28 passed（本节当时是 7 条）。

### 10.1 过程中修掉的两个真 bug

1. **编码不兼容**：`word::encode` 把 0 编成 `Zero`（为了让线性阈值忽略填充），
   而阈值门 `sign(x + y − 1)` 需要 `{±1}`——`Zero` 会让 AND 门输出 `Zero` 而不是 `Neg`。
   编译器因此改用独立编码 `encode_sym`（`0 → Neg`）。
2. **AND 项的符号位接错**：`a = 0` 的项要接 `−sym`，第一版接成了 `+sym`，
   导致「读 0」和「读 1」用同一个门。

这两个都是「提取器和参考程序一起犯错也看不出来」的反例——正因为有独立编译器，
才暴露出来。这是 M0f 存在的理由。

### 10.2 未证

- 已测十个程序：`parity`、`mod3`、`paren`、`four_sources`（4 源）、`ends_with_1`、
  `contains_01`（3 源）、`mod5`（5 状态）、`star8`（8 状态、9 源）、`mod10`（10 状态）、
  `mod20`（20 状态），在变长域（长度 ≤ 3）上都是
  「状态数 / 转移表 / 接受集」逐项相等。
- End 冻结已就位（3 符号 + 自环），不再是缺口；原先「三项 OR 阈值门」的障碍
  由 §10.3 的常量单元方案消掉了。
- 编译器仍要求 DFA 状态数 ≥ 1、`max_len ≥ 1`；空 DFA 未测。
- 只测了小 DFA（≤5 状态、≤4 源）；更大的程序未测。
- 编译网络的状态位已有口径（§9.2：OR 层前 `k` 个单元），7 个程序 × 3 步都验证了
  `live_units() > 0`；但**每个状态位分别承重多少**还没有逐单元读数，只断言了非零。



### 10.3 OR 扇入：用常量单元补阈值

`OR(x1..xn) = sign(Σxi + (n−1))` 里的 `n − 1` 不能写成 bias（bias 只能 ±1/0），
但可以由 `n − 1` 个恒为 `Pos` 的常量单元供给——权重全 +1，阈值自然推到 `n − 1`：

- 全 `−1`：`−n + (n−1) = −1` → 拒绝；
- 任意一个 `+1`：`(2−n) + (n−1) = 1` → 接受。

于是每步仍是 2 层（AND + OR），不需要树形归约。这条把原先的「≤2 源」限制去掉了，
`four_sources` 程序（4 源）验证了 n = 4。

同样的结构也适用于输出层的「多接受状态」OR。


### 10.4 多域闭环与 End 自环性质

- `compile_then_decompile_across_max_len`：6 个程序 × `max_len = 1..=4`，每一档都检查
  状态数 / 转移表 / 接受集逐项相等（共 24 组）。
- `end_padding_is_inert`：同一串在 4 位域与 5 位域上的判决必须一致——这是 End 自环的
  直接性质；冻结逻辑一旦写坏，这条会最先红。
- `from_accepts_is_well_formed`：`len = 0..=6` 的 Rust 夹具，逐项检查
  `states == accept.len()`、`start < states`、每个 `delta` 目标是 `< states`；
  这是抽样锚点，对应 Lean `fromAccepts_wf` 的模型级来源证明，不是它的替代。
- `generic_dfa_cell_matches_run`：手写 4 状态、每目标 2 源的 DFA，`max_len = 1..=4`
  全串检查 `recurrent::run` 的最终接受与每步状态 one-hot 都等于显式 `Dfa`；
  这是通用 cell 夹具，但不是 Lean 模型 = Rust `compile_cell` 的 refinement 证明。
- `from_accepts_accept_table_matches_predicate`：`len = 0..=6`，对每个
  `w ∈ all_words(len)` 检查 `dfa.accept[dfa.state_of(bits)] = accepts(w)`；
  对应 Lean `fromAccepts_accept`，是抽样锚点。整串 `run` 的声明域等价由 Lean
  `fromAccepts_run_eq` 证明；Rust 侧另有 `from_accepts_run_matches_predicate`
  在同一 `len` 范围抽样检查 `dfa.run(bits) = accepts(w)`。
- `generic_compile_cell_weights_match_lean`：同一台手写 4 状态 DFA，按
  `rows, cols, 行主序权重, 偏置` 平铺 `compile_cell` 的两层，断言 176 个整数与
  Lean `WSPLogicCellRefine.genericCellWeights`（`decide` 证明）逐位相等。它把
  “同构造”升级成“固定夹具逐位相等”，但仍不是任意 DFA/任意 `max_len` 的 refinement。

`cargo test --release` 当前 28 passed（本节当时是 9 条）。


### 10.5 规模上限

| 程序 | 状态数 | 最大转移源 |
|---|---|---|
| `parity` / `mod3` / `paren` / `ends_with_1` | 2–3 | 2 |
| `four_sources` | 3 | 4 |
| `contains_01` | 3 | 3 |
| `mod5` | 5 | 2 |
| `star8` | 8 | **9** |
| `mod10` | 10 | 2 |
| `mod20` | **20** | 2 |

十个程序全部闭环通过。规模到 **20 状态、9 源**都没有撞到结构上限；成本主要落在
线性宽度（`and_w = 3k + dim_in + c`、`or_w = k + dim_in + c`）与层数（`2·max_len + 2`）。

`star8` 是最重的一档：9 源需要 8 个常量单元，`max_len = 3` 时 `and_w = 41`。

### 10.6 读回方向：从 `compile` 权重恢复 DFA

`WSPLogicCompileExtract` 只读 `compile` 的三层权重，不调用训练、不拟合：

| 读数 | 位置 | 语义 |
|---|---|---|
| `readStart` | `compileInit.b` 前 `k` 行中唯一 `.True` | DFA 起点 |
| `readAccept` | `compileOut.w` 第 0 行前 `k` 列 | 接受集 |
| `readTarget` | `compileOr.w` 第 `j` 行第 `q*3+a` 列的 `.True` | `step3 q a = j` |
| `readDfa` / `extractDfa` | 以上三者 | 读回的 `Dfa` |

关键定理：`readDfa_compile` / `extractDfa_compile` 读回的不是原 `d`，而是
`{ d with delta := normalizedDelta d }`；`normalizedDelta d` 对每个 `q < k` 取
`(d.step3 q 0, d.step3 q 1)`。原因不是证明偷懒，而是 `Dfa.WF` 只约束
`start < accept.length` 与每个显式/缺省 `delta` 目标界内，不要求
`delta.length = accept.length`；缺失 `delta` 在 `Dfa.step` 里本来走自环
`(q,q)`，所以归一化是能读到的**最精确**版本。若源 `d` 的 `delta` 已显式给满
`k` 行，`extractDfa_compile_exact` 进一步给出 `extractDfa d maxLen = d`。
`readDfa_wf` / `extractDfa_wf` 证明读回仍良构；`readDfa_run_eq` / `extractDfa_run_eq`
证明任意二值串上 `run` 与源 DFA 一致。

边界：`k` 由 `d.accept.length` 传入，不由层表形状反推；`maxLen=0` 时实际
`compile` 没有 OR 层，`extractDfa d 0` 读的是分解出的 `compileOr` 子层，不是实际
`Net` 权重，不能当作 `maxLen=0` 的净读回；`extractDfa_*` 的 `#print axioms` 含
`Classical.choice`，与 `WSPLogicCompileAny` 的 choice-free 层不变式不同。还没有
Rust 权重级读回差分，`scripts/wsp_compile_refine.py` 只比对编译输出。

### 10.7 逐点 edit DSL：规则语义与事务桥

`WSPPatchDsl` 在 `WSPPatchTx` / `WSPDiff` 上定义一个四构造子规则：

| 规则 | 语义 | 已证结论 |
|---|---|---|
| `nop` | 不改 | `apply_nop`：恒等 |
| `write i t` | 把坐标 `i` 写成 `t` | `apply_write_same`（同值保持）；`apply_write_get?_ne`（其余坐标 frame） |
| `diffTo target` | 从当前状态差分到 `target` | `apply_diffTo`：等长时恰好到达 `target` |
| `seq r₁ r₂` | 先 `r₁` 后 `r₂` | `apply_seq`：组合语义 |

`Rule.patch` 把规则编译成 `Patch`；`apply_eq_applyAux_patch` 证明
`Rule.apply` 与 `applyAux s (Rule.patch s)` 逐坐标一致。于是规则直接复用
`WSPPatchTx` 的事务执行：`Rule.run_applied_final` / `Rule.run_after_ok` /
`Rule.run_final_cases` 给出成功、后置成立、回滚零改动三种结果。实现侧固定锚点
`xorBreakRule_patch` / `xorBreakRule_apply` / `xorRestoreRule_apply` 与
`breakPatch` / `xorState` 对齐；`xorRestoreRule_apply` 证明“破坏一格再用
`diffTo` 差分回去”组合后回到原状态。

边界：只覆盖逐点 `SetTrit`，Rust 的 `SetBias` / `SetScale` / `SwapRows` /
`NegateRow` / `SetTile` / `FillTile` 未进逐点模型；逐点 DSL 没有 Rust 解析器或
规则级差分锚点（结构级执行路径见 §10.8 / §10.9）。`apply_diffTo` 依赖
`WSPDiff.diff_spec`；`WSPPatchTx` / `WSPDiff` / `WSPPatchDsl` 的全部定理
已 choice-free（`#print axioms` 只出现 `[propext]` / `[propext, Quot.sound]`
或无公理），并由 `scripts/lean_choice_free.py` 守门。这是“规则语义已证”，
不是“任意编辑程序都已有证明”。

### 10.8 结构级 gauge DSL：换位 / scale 的语义与组合

`WSPGaugeRow` 先把换位原语推广到任意第 `i` / `i+1` 个单元：
`swapTwoAt i l = take i l ++ swapTwo (drop i l)`；`preAct_swapTwoAt` 证明同一位置
同时换权重行与输入时 pre-activation 不变；`Layer.act_swapRowsAtAdj` /
`Layer.act_swapColsAtAdj` 给单层行/列换位；`forward_swap_units_row_at` 把它接到
任意前缀 / 后缀的两层网络，结论是任意输入上前向逐位不变。

`WSPGaugeDsl` 在结构层上定义规则：

| 规则 | 作用 | 已证结论 |
|---|---|---|
| `nop` | 不改 | `apply_nop`：恒等 |
| `swapAdjacent k` | 第 `k` 层前两行 + 第 `k+1` 层前两列互换 | `forward_eq`：任意输入上前向逐位不变 |
| `swapAdjacentRow k i` | 第 `k` 层第 `i`/`i+1` 行 + 第 `k+1` 层第 `i`/`i+1` 列互换 | `forward_eq`：同上，任意 `i` |
| `negateRow k i` | 第 `k` 层第 `i` 行取反 + 第 `k+1` 层第 `i` 列取反 | `forward_eq`：任意输入上前向逐位不变 |
| `setScale k i v` | 改第 `k` 层第 `i` 个 scale | `forwardLayers_setScaleAt`：三值前向恒等 |
| `seq r₁ r₂` | 先 `r₁` 后 `r₂` | `apply_seq` + `forward_eq` 的 `seq` 分支 |

`swapAdjacentAt_prefix` / `swapAdjacentRowAt_prefix` 证明换位只动目标两层；
`GaugeRule.Safe` 是参数化前提（层表拆成 `pre ++ L0 :: L1 :: post`、`pre.length = k`、
行/偏置等长、目标列在界内、下一层列数等于前缀实际输出长度）；`setScale` 恒安全。
`GaugeRule.forward_eq` 给出任意前缀/后缀的语义不变；`GaugeRule.apply_swap_swap`
证明同层前两个单元换两次回到原网；`xorSwap_apply` / `xorSetScale_apply` 是 XOR
夹具上的具体展开锚点。关键定理 `#print axioms` 为 `[propext, Quot.sound]`，无
`Classical.choice`。

组合律（新增，2026-12-09）：

| 定理 | 内容 |
|---|---|
| `swapTwoAt_swapTwoAt` | 任意第 `i` 个位置的换位是对合：`swapTwoAt i (swapTwoAt i l) = l` |
| `Layer.swapRowsAtAdj_involutive` | 单层行换位换两次回原层 |
| `Layer.swapColsAtAdj_involutive` | 单层列换位换两次回原层 |
| `swapAdjacentRowAt_prefix_involutive` | 前缀 + 目标两层 + 后缀的层表，换两次回原表 |
| `GaugeRule.apply_swap_swap_row` | 任意第 `row` 个位置连换两次，网络逐位回原网 |
| `setScaleAt_setScaleAt` | 同一层同一行连续改 scale：后写覆盖先写 |
| `GaugeRule.apply_setScale_setScale` | 规则级 last-write-wins |
| `GaugeRule.setScale_safe_iff` / `setScale_zero_not_safe` | `setScale` 的 `Safe` 等价于 `0 < value`，零 scale 被拒 |
| `GaugeRule.apply_seq_assoc` | `seq` 的结合律（函数复合结合） |

公理面：`swapTwoAt_swapTwoAt`、`setScaleAt_setScaleAt` 只有 `[propext]`；
`apply_swap_swap_row`、`swapAdjacentRowAt_prefix_involutive` 为
`[propext, Quot.sound]`；均无 `Classical.choice`。这些是 Lean 语义定律；
Rust 侧执行路径见 `crates/trit-wspace/src/gauge.rs` 与 `tests/gauge_rule.rs`，
固定向量锚点由 `scripts/wsp_gauge_align.py` 比对。但这仍不是
“Lean 模型 = Rust 任意网络实现”的 refinement。

边界：`swapAdjacentRow` 只覆盖相邻的 `i`/`i+1` 对，不是任意 `i`/`j` 对；
`setScale` 的 Lean `Safe` 现在要求 `0 < value`，与 Rust 的正 scale 约束对齐；
`Rat` 的有限性自动成立，但 Rust `f32` 仍会额外拒绝 `inf`/`NaN`，所以不是逐位
相同的 guard；`Safe` 是 Lean 命题，Rust 侧 `GaugeRule::check` 是可执行结构检查，
不是对 `Safe` 的等价性证明。Rust 解析器解析五种原子规则和二元复合
`seq (r1) (r2)`，但不是任意规则表达式；`SetBias` / `SetTile` 等结构级规则仍未建模。

### 10.9 整行取反：`NegateRow`（2026-12-10）

`WSPGaugeNeg` 补了第三条结构规则：第 `k` 层第 `i` 个输出单元整行取反（权重行与
偏置一起取反），同时把第 `k+1` 层第 `i` 列权重取反。核心引理：

| 定理 | 内容 |
|---|---|
| `preAct_negateRow` | `preAct (w.map neg) x b.neg = -preAct w x b` |
| `Layer.act_negateRowAt` | 单层第 `i` 行取反后，输出只在第 `i` 位取反 |
| `preAct_negateCol` | 权重行与输入第 `i` 位同时取反，pre-activation 不变 |
| `Layer.act_negateColAt` | 下一层第 `i` 列取反、输入第 `i` 位取反，整层输出逐位不变 |
| `forward_negate_units_at` | 任意前缀 / 后缀、任意输入上，两层取反后整链输出逐位不变 |

对合律（同批补）：

| 定理 | 内容 |
|---|---|
| `List.set_map_involutive` | 对合函数 `f` 连续两次写同一位置，列表回到原样 |
| `Layer.negateRowAt_involutive` | 单层第 `i` 行取反两次回到原层 |
| `negateCol_row_involutive` / `Layer.negateColAt_involutive` | 单行 / 单层第 `i` 列取反两次回到原行 / 原层 |
| `negateRowAt_prefix_involutive` | 任意前后缀中，目标两层取反两次回到原层表 |
| `GaugeRule.apply_negate_negate` | 任意位置整行取反两次，网络逐位回到原网 |

`GaugeRule.negateRow` 已接进 DSL：`negateRowAt_prefix` 证明只动目标两层，
`GaugeRule.Safe` 要求目标层有下一层、行索引在 `L0.w` 与
`L0.act (forwardLayers pre x)` 内、下一层每行列数匹配；`forward_eq` 覆盖该分支，
`xorNegate_apply` 是 XOR 夹具上的展开锚点，`xorNegate_forward` 在四个布尔输入上
由 `decide` 验证取反后的 XOR 网与原网逐点相同。关键定理 `#print axioms` 为
`[propext, Quot.sound]`，无 `Classical.choice`。

边界：只作用于非末层；`Layer.negateRowAt` 只检查 `l.w.length`，不检查 Rust 侧
`rows` 元数据；对合律是 Lean 语义，不替代 Rust 侧执行 guard。Rust 侧已补
`GaugeRule::NegateRow` 的解析、`check` / `apply` 与 XOR / 三层网穷举测试，
`scripts/wsp_gauge_align.py` 另比固定向量；这仍是固定夹具和小网穷举，不是任意
网络的 Rust 源码级 refinement。

### 10.10 规范化：隐藏层的行序 + 行符号（2026-12-10）

Rust `gauge::normalize_rules` 把已证规则组成确定性策略：先把每一层（含输出层）
的 scale 统一改成 1；再对每个隐藏层 `0..depth-1`，逐行检查首个非零
`(权重, 偏置)`，为负则发 `negate-row`；最后按 `(权重, 偏置)` 字典序，用
`swap-adjacent-row` 冒泡排序。从第 0 层推进到最后一层隐藏层，输出层不做行置换/
取反，因为那会改变前向函数。`normalize_rule` 把整个序列折叠成一条 `seq`，仍走
单个 `Patch` 事务；`normalize` 返回克隆后的规范网。带残差跳连的层直接拒绝，
因为现有 gauge 引理不覆盖 `resid`。

`tests/gauge_rule.rs` 现有 29 条测试。`normalize` 侧覆盖固定三层网和 32 个随机
种子的前向不变 / 幂等 / 单条 gauge 规则不变性，并保留两条退化反例。跨语言锚点
`normalizeRule` 和 `canonical-net` 固定代表由 `GaugeDump.lean` 和 Rust example
各跑一遍，脚本当前输出 `26 条规则 / 594 个用例`。

**精确表示唯一性**：新增 `gauge::canonicalize`。它先在 `normalize` 的任意轨道点
上把所有 scale 归一，再枚举每个隐藏层的全部“行置换 × 行取反”（`rows! · 2^rows`
个候选），按包含 shape / 权重 / 偏置 / scale bits / `bias_f32` bits / resid 的
序列化键取字典序最小。因此它是有限轨道上的精确最小元，
`canonicalize(g(n)) = canonicalize(n)` 对 `swap-adjacent-row`、`negate-row`、
`set-scale` 及其复合成立，重复行和全零行也被覆盖。`normalize` 之后普通网（无
`bias_f32`）的 scale 全为 1.0、`resid` 为假，键的定长尾部因此逐位恒定；Lean
`KeyLt.append_same_right`（等长键拼上相同后缀不改变序）加 Rust 锚点
`layer_key_tail_is_constant_for_normalized_networks` 说明比较只看三值权重 + 偏置
前缀，模型忽略尾部不丢判别力。测试覆盖固定三层网的 6 条
单规则、8 个随机网的单规则 / 复合规则、seed 20 / 25 两个退化反例，以及幂等；
候选预算按**单层候选数**计：`MAX_LAYER_CANDIDATES = 12_000_000`，可覆盖
`6 行 + 3 行` 隐藏层中最大的 `46_080`、`7 行单隐层` 的 `645_120`，也覆盖
`8 行单层` 的 `10_321_920`；9 行单层的 `185_794_560` 会被拒绝。全轨道总候选数是
各层候选数的乘积，可以超过单层上限：`7 + 3` 隐藏层为 `30_965_760`，`7 + 6`
隐藏层为 `29_727_129_600`，`7 + 7` 隐藏层为 `416_179_814_400`，三者都已走生产
路径。真正限制搜索的是 `MAX_SEARCH_NODES` 与 `MAX_SCAN_WORK`。
候选不在搜索前整层物化：置换按字典序滚动、掩码按二进制递增，用游标枚举；过滤
阶段只记候选编号，展开阶段再用 factoradic 反排名按编号复原。两条路径顺序一致由
`signed_permutation_enumeration_matches_index_order` 在 `rows ≤ 4` 上与整层枚举
对拍。
`canonicalize_with_rules` 另把整条路径折叠成一条 `seq` 规则，测试在固定网和
8 个随机网、7 行单隐层网、7+3、7+6 和 7+7 隐藏层网上确认 `rule.apply(原网)` 与
原网逐位得到同一规范网。
搜索按层构造规范键，三层精确过滤叠在一起：**每层**先只保留达到本层最小层键的
候选；同层候选数达到 `1024` 时把变换后逐位相同的网络合并；前缀相等时再用当前层
最小层键作可采纳下界。第一层的过滤依据是“全局键以逐层键为前缀”，层键严格更大的
候选不可能成为全局最小元，所以在任何一层都是精确过滤、不是近似；实现上先按当前
游标里的首行行号与首行取反位查一张 `rows × 2` 的表做预筛（层键在 shape 之后紧接
着就是第 0 行），再只给存活者算完整层键。`Canonicalization` 同时返回全轨道候选数
`candidates`、搜索展开节点数 `expanded`、实际叶节点数 `visited`、剪枝节点数
`pruned`、兄弟状态合并数 `deduped`、层内下界剪枝数 `bounded`（`bounded` 是
`pruned` 的子集）、各层被最小层键过滤掉的候选数之和 `filtered` 与各层过滤实际
比较过的候选数之和 `scanned`（都按“节点 × 候选”计，不是去重后的网络数；被过滤
的候选没有进入递归，不计入 `expanded`）。
内部测试用独立的全枚举实现作为 oracle，在 16 个 `[3,3,3,2]` 随机网上逐位对拍；
另加 `[3,4,4,2]` 双隐层 oracle，4 个种子各 `147_456` 个叶候选，逐位一致。
5 行隐藏层网候选数 `184_320`，6 行隐藏层网候选数 `2_211_840`，7 行单隐层网
候选数 `645_120`，7+3 隐藏层网 `30_965_760`，7+6 隐藏层网
`29_727_129_600`，7+7 隐藏层网 `416_179_814_400`，8 行单隐层网
`10_321_920`，都已走生产路径并检查 `visited < candidates`。搜索展开节点另有
`MAX_SEARCH_NODES = 500_000` 上限，各层过滤累计扫描另有
`MAX_SCAN_WORK = 64_000_000` 上限（8 行单层约 `10_321_920`，8+8 约
`3 × 10_321_920`），两者超限都报错而不退回启发式；节点预算与扫描预算的拒绝路径
各有独立单测。
8 个 `[3,6,3,2]` 随机种子现在的测量结果为：`filtered = 46_125..=46_217`、
`expanded = 3..=8`、`visited = 1..=3`、`pruned = 0..=1`、单网 `15..=22` 毫秒；
只有根层过滤时同批种子是 `expanded = 50..=149`、约 `80` 毫秒，未过滤时是
`expanded = 73_729..=140_017`、约 `0.58..=0.80` 秒。8 个 `[3,7,2]` 随机种子的
测量为：`filtered = 645_116..=645_119`、`expanded = 2..=5`、`visited = 1..=4`、
release 约 `17..=37` 毫秒（整层物化一版 release `24..=48` 毫秒、debug
`0.22..=0.36` 秒）；7 行全枚举 oracle 与生产路径逐位一致。`[3,7,3,2]` seed 0
为 `filtered = 645_210`、`expanded = 7`、`visited = 2`、release 约 `11` 毫秒；
`[3,7,6,2]` seed 0 为 `filtered = 829_428`、`expanded = 13`、`visited = 4`、
release 约 `15` 毫秒；`[3,7,7,2]` seed 0 为 `filtered = 3_225_592`、
`expanded = 9`、`visited = 2`、release 约 `59` 毫秒（整层物化一版 debug 约
`0.91` 秒）。`[3,8,2]` 的 4 个随机种子为 `scanned = 10_321_920`、
`filtered = 10_321_918..=10_321_919`、`expanded = 2..=3`、`visited = 1..=2`、
release 约 `167..=328` 毫秒、debug 约 `1.9..=5.2` 秒。作为对照，只做根层过滤时
7+3 / 7+6 的 `expanded` 是 `101` / `184_325`，7+7 会在 `500_001` 节点、约
`8.7` 秒后报节点预算。
7+6 和 7+7 没有可枚举的 oracle，改用 gauge 不变性替代：对 5 条单规则变换后的网
重新规范化，结果与原点规范形逐位相同，说明逐层过滤没有丢掉最小元。
最坏复杂度仍是阶乘级，单层候选上限、节点预算与扫描预算才是运行时间的硬边界。
候选数达到 `1024` 的层另做兄弟状态去重：变换后先取包含每层全部字段的网络键，
键相同即网络逐位相同，只保留第一条路径；启用与否按过滤前的层内候选数判断，
避免精确过滤把分支数降到阈值以下后失去合并。这不是近似，也不会改变最小元。
5 行重复行网（候选 `3_840`）已与全枚举 oracle 对拍逐位一致，并同时触发层内过滤
和兄弟去重。前缀相等时的精确下界只对候选数不超过 `1024` 的层计算，避免大层
平方级扫描。
退化轨道另测了三类 6 行网：六个隐藏行完全相同（非零）时，层内过滤掉 `45_990`
个候选，`expanded` 为 `181`、`visited` 为 `90`、`pruned` 为 `75`、`bounded`
为 `75`、`deduped` 为 `630`，约 `56` 毫秒；六个隐藏行全为零时全轨道层键相同
（`filtered = 0`），兄弟状态去重把根层 `46_080` 个分支折叠成 1 条，最终
`expanded = 50`、`visited = 48`、`pruned = 0`、`deduped = 46_079`，约 `0.47`
秒完成；第一隐藏层全零、但出边 6 列互不相同且不成负配对时 `filtered = 2_538`，
层内下界把 `expanded` 压到 `46_135`、`visited` 为 `54`、`pruned` 为 `46_026`、
`bounded` 为 `46_026`，约 `2.55` 秒完成，规则重放逐位一致，不再退回启发式。

**跨父节点缓存的负结果**：曾计划把“同一层、同一行数的 kept 编号表”按层号缓存一次，
省掉深网多个父节点的重复扫描。这个前提不成立：父节点的行置换会在子层上诱导列置换
（`swap-adjacent-row k r` 同时换第 `k+1` 层的第 `r`/`r+1` 列），而 kept 是“全轨道
层键取最小”之后的候选编号集合，层键又是行主序的位置序列，列序一变比较顺序就变。
对 4×3 双隐层网把第 1 层整体左右翻转（`[3,4,3,2]`，6 个种子），kept 集合 6/6 全部
改变，且多次是长度不变、内容不同——按层号复用会静默返回非最小元。所以每个节点各
扫一遍本层候选不是重复劳动。唯一成立的缓存键是层内容的纯函数（内容相同才可复用），
而不同父节点的层内容通常不同，非退化网命中率接近零；退化网本来就靠兄弟去重合并。
自同构剪枝也没有实现。

**同内容行枚举去重的负结果**：退化网里若干行逐位相同，看上去可以在枚举阶段只留
“每个内容排列一个代表”（同类行号递增回填），省掉 `n!` 里重复的那部分。试过之后
`prefix_pruning_matches_exhaustive_search_and_actually_prunes` 在 seed 15 上立刻
给出与全枚举不同的最小元：`swap-adjacent-row k r` 换第 `k` 层第 `r`/`r+1` 行的
同时会把第 `k+1` 层的第 `r`/`r+1` 列一起换，同内容行让第 `k` 层逐位不变，但下一层
这两列通常不同，于是两个候选的网络并不相同、子树不能合并。机制钉在常驻测试
`identical_hidden_rows_still_need_their_own_subtree`（本层相等、下一层不等、整网键
不等），Lean 侧对应 `WSPGaugeRow` 的两条引理：`swapTwoAt_eq_self_of_getElem?_eq`
（相邻两位相等时 `swapTwoAt` 不动列表）与 `Layer.swapRowsAtAdj_eq_self`
（同内容行的相邻换位在本层是恒等，公理面 `[propext]`）。所以退化网只能靠展开后的
兄弟状态去重合并，枚举阶段的去重仅对“整网逐位相同”成立。

**局部 tie-break 负结果**：在 `normalize` 上试过把下一层对应列加入排序键，并对
全零行按出边首个非零定符号，仍在 seed 16 的 `swap-adjacent-row 1 1` 上失去精确
不变性；再改成反复执行 `normalize_rule` 到不动点，在 64 轮内出现振荡不收敛。
这说明局部行键 + 出边列不足以做全局规范形，必须像 `canonicalize` 一样枚举整个
轨道，或显式商掉退化单元。

边界：`canonicalize` 是 Rust 侧的有界暴力枚举。Lean 侧现在已有**抽象搜索层的
全局最小性**：`ChoicesOf` 定义任意完整路径，`LayerwiseArgmin` 定义逐层 argmin，
`layerwise_argmin_is_global_min` 证逐层 argmin 的拼接不被任何完整路径严格击败，
`exists_global_minimum` 证任意非空等长层栈都能构造出这样一条链（公理面
`[propext, Quot.sound]`，无 choice）。但它仍不是 Rust `canonicalize` 的端到端
refinement 定理：`Net` 的具体状态转移（剪枝与 incumbent 更新的控制骨架已由
`WSPCanonicalSearch` 覆盖，前缀与层下界两条早退的子树精确性由 `WSPCanonicalPrefix` 覆盖，逐层 argmin 过滤的可执行枚举由 `WSPCanonicalLayerSearch` 覆盖，状态依赖分支由 `WSPCanonicalStateSearch` 覆盖单步 argmin、保留子树全局最小与同余前提下的兄弟去重，并已由 `LayerShaped` / `StateShaped` 推出存活与等长前提，但尚未接真实 `Net`）、`layer_key` 的 f32 尾部结构（已抽成
`WSPGaugeFullKey`，但实际位模式转换仍未证）、`layer_choices` 的候选数到节点代价
映射与预算截断不在模型内。任一隐藏层
的候选数超过 `12_000_000`（即 9 行及更大单层），或搜索节点超过 `500_000`，或各层
过滤累计扫描超过 `64_000_000` 的网络会被拒绝。全轨道总候选数可以超过
`12_000_000`，例如 7+3、7+6 和 7+7 隐藏层；总乘积本身不是拒绝条件。
惰性生成已接入：置换与取反掩码按编号游标枚举，过滤只记编号、展开再按编号复原，
7 行层不再需要约 `92 MB` 的整层候选，8 行单层因此进入生产路径（release
`167..=328` 毫秒）。仍未做的是全局状态缓存与自同构剪枝——按层号缓存层筛结果已被
反例否掉：父节点的行置换会在子层上诱导列置换，kept 集合随列序改变（6 个 `[3,4,3,2]`
种子 6/6 改变，见 `column_permutation_changes_kept_set`），只有按层内容作纯函数
缓存才成立，而非退化网的层内容逐父节点不同。退化网（所有隐藏行完全相同）仍要为每个
候选构造一次变换后的网络键才能发现重复，8 行这种网会慢到秒级但不报错；枚举阶段按
“同内容行”去重也不成立（本轮负结果，见上），只能靠展开后的兄弟状态合并。输出层不排序，
残差层拒绝；`bias_f32` 只进入键，不参与 gauge 语义。

退化 8 行已实测（`measure_degenerate_eight_hidden_rows`，release，`usize::MAX` 单层
上限只为测量）：输出层列对称时 `expanded = 2`、`deduped = 40_319`、`1.37 s`；输出层
列不对称时 `expanded = 561`、`deduped = 39_760`、`1.37 s`。瓶颈是根层把 `10_321_920`
个候选扫一遍（`scanned = 10_321_920`），不是展开。生产预算下的验收锚点是
`canonicalize_accepts_degenerate_eight_hidden_rows_under_budgets`（release `1.38 s`，
debug `13.8 s` 故标 `#[ignore]`）：`scanned <= MAX_SCAN_WORK`、`expanded <
MAX_SEARCH_NODES`、`deduped > 0`、规则重放逐位一致。同一轨道的验收锚点是
`canonical_form_is_orbit_invariant_at_eight_rows`（release `1.18 s`）：8 行规范网
再规范一次不动，且换位 + 取反 + 改 scale 之后的网仍落到逐位相同的规范网。结论：**保留 8 行在界内，接受约
1.4 秒**；按层内容作纯函数缓存的收益只在“同一层内容被多个父节点重复访问”时出现，
而这只在更深的退化网里可能发生，当前不做。随机 8 行仍为 `167..=328 ms`。

产品口径已固定（`canonical.rs` 模块文档同载）：`canonicalize` 保持显式精确 API，
不替换 `normalize`——`normalize` 永远成功且快，`canonicalize` 有秒级代价并可能因预算
报错；9 行单层是明确边界，报错带层号、候选数 `185794560` 与上限 `12000000`，且在搜索
开始前就拒绝（`stats.nodes == 0`，`single_layer_budget_rejects_nine_rows_before_searching`），
不静默退回启发式；只枚举隐藏层，因为输出层行是带标签输出单元，置换会改变语义；残差层
拒绝，因为 `y = sign(act(x) + x)` 把输入直接加进输出，行置换/取反不再构成 gauge；
`bias_f32` 进键的理由是它是导出读数，键里带位模式才能不把“同权重不同读数”判成等价。

**逐层过滤的 Lean 定理**：`lean/TritFormal/WSPCanonicalKey.lean` 把“层键更大的候选
不可能成为全局最小元”抬高一层。`KeyLt` 是与 Rust `Vec<i64>::cmp` 同序的字典序
（`[]` 小于任何非空表，其余逐位比）；`KeyLt.append_of_length_eq` 证等长前缀严格更小
⇒ 拼上任意后缀仍严格更小；`layer_filter_excludes_candidate` 直接用真实 `Layer` 的层键
骨架（`layerKey` = `rows`、`cols`、行主序权重、偏置）实例化这条结论；
`KeyLt.append_same_left` 证层键相等时先后完全由后缀决定，所以并列候选必须全部保留
（过滤不能只留一条）；`equal_length_is_necessary` 给反例说明等长前提不能去掉——
`[0] < [0, -1]` 但 `[0, 5] > [0, -1]`。`layerKey_length` / `layerKey_length_eq` 把
“同形状层键等长”写成可用的前提；这个前提已不再是假设：`KeyLengthShape` 把它收成
谓词（行长之和 + 偏置长度），`Layer.swapRowsAdj_keyShape` /
`Layer.swapRowsAtAdj_keyShape` / `Layer.negateRowAt_keyShape` /
`Layer.negateColAt_keyShape` 证明换位与取反都保住它（`swapTwoAt_map` /
`swapTwoAt_length` / `swapTwoAt_sum_nat` / `sum_map_length_set` 是底层引理），
`KeyLengthShape.trans` 覆盖有限步复合，`layer_filter_excludes_swapRowsAtAdj` 就是
从模型内部拿到等长前提的过滤版本。再往上是整条 DFS 链：`KeyLt.asymm` 与
`KeyLt.trichotomy`（等长三分）之后，`SearchOk` 把搜索描述成一串“本层候选等长、
`c` 是 argmin、`a` 是任意替代”的层，`levelwise_argmin_not_beaten` 沿层数归纳证明
“逐层取最小层键拼出的键不会被任何每层各选一个的组合严格击败”。`SearchOk` 的
“本层 argmin”也不是假设：`exists_argmin` 证非空、等长候选表里必存在不被严格击败的
元素（`KeyLt.trans` 串起“更小”），`searchOk_singleton` 把它接成 `SearchOk` 实例，
所以逐层过滤不会剪空一层。公理面：
`append_of_length_eq` / `append_same_left` /
`layer_filter_excludes_candidate` / `layer_ties_must_both_survive` 只有 `[propext]`，
`layerKey_length` / `layerKey_length_eq` / `equal_length_is_necessary` 为
`[propext, Quot.sound]`，四条 `*_keyShape`、`KeyLt.asymm` / `KeyLt.trichotomy` 与
两条过滤辅助定理也不超过 `[propext, Quot.sound]`，`levelwise_argmin_not_beaten`
同样如此，全部无 `Classical.choice`、无 `sorry`，`lake build` 86 个
job 全过。Rust 侧另加可复算锚点 `layer_key_lengths_match_and_prefix_order_extends`：
在 `[3,4,3,2]` 的 4 个种子上取 64 个候选层键，断言层键长度等于
`2 + rows*cols + |b| + 定长尾部`、同层候选层键彼此等长（含全行取反的候选）、且
“层键更小 ⇒ 拼后缀后整键更小”在真实 `layer_key` 与 `Vec<i64>` 比较上成立。
第二个锚点 `levelwise_argmin_leaf_is_global_min`：把 `[3,3,3,2]` 第 1、2 层的真实
候选层键当独立维度（48 × 48），逐层取最小层键拼出的叶子在 2304 个组合里不被严格
击败——这是抽象乘积上的锚点，不是整网穷举 oracle。第三个锚点
`layer_filter_keeps_exactly_the_minimal_candidates`：对 `[3,4,3,2]` / `[3,5,3,2]`
的 4 个种子逐层枚举全部候选键，断言 `choices_at_min_layer_key` 返回的 kept 恰是
达到最小层键的编号集合、且非空。第四个锚点
`first_row_prefilter_never_drops_the_minimum`：独立重算“首行行号 × 符号位”的行键
（不复用生产预筛代码），断言凡被预筛丢掉的候选，其层键都严格大于全局最小层键、
也不在 kept 里；夹具里预筛确实丢掉过候选（非空断言），对应 Lean
`CanonicalKey.first_row_filter_excludes_candidate`（`layerKey_row_decomp` 把层键拆成
`rows :: cols :: 首行 ++ 其余`）。
不夸大的部分：抽象搜索层的“逐层 argmin = 全局最小”已由
`LayerwiseArgmin` / `layerwise_argmin_is_global_min` / `exists_global_minimum`
证明；但这不是 Rust `canonicalize` 的端到端 refinement 定理——`layer_key` 里
`scale` 的 f32 位模式、`bias_f32` 与 `resid` 段的**结构**已由
`WSPGaugeFullKey.fullLayerKey` 抽成显式尾部，实际位模式取值仍不在 Lean 内
（它们只是等长定长尾部，不参与这条论证）；`search` 的剪枝与 incumbent 更新
骨架已由 `WSPCanonicalSearch.visit_sound` 覆盖，前缀与层下界两条早退的子树精确性另由
`WSPCanonicalPrefix.PruneAt.all_above` 覆盖，但它们还没有和真实 `Net` 状态、
`layer_choices` 的代价映射与累计预算合成同一个状态机；保长性质对单条原语成立且
可复合；置换这一半另由
`lean/TritFormal/WSPGaugePerm.lean` 的 `perm_reachable_by_adjacent_swaps` 覆盖——
任意 `List.Perm` 都是有限个 `swapTwoAt` 的复合，对应 `signed_permutation_rules` 的
换位部分；候选表的规模也落在同一文件：`inserts` / `permsOf` 用插入法枚举排列、
`allMasks` 按长度枚举符号模式，`signedOrbit_len` 证 `n! · 2^n`（与
`signed_permutation_count` 同一公式），`perm_of_mem_permsOf` / `mem_allMasks` 给出
“枚举出的每个排列都是真排列、每个符号模式长度都正确”的成员刻画
（`signedOrbit_sound` 是两者的合成）；不遗漏由 `perm_mem_permsOf` 覆盖：对 `l`
归纳，`a :: l` 的任一排列删掉首个 `a`（`eraseFirst`）后仍是 `l` 的排列
（`eraseFirst_perm`），按归纳假设落进 `permsOf l`，再插回原位
（`eraseFirst_mem_inserts`）即得，于是 `mem_permsOf` 双向成立、
`mem_signedOrbit` 写成“原表的排列 ∧ 长度正确的符号模式”。不重复也补上了：
`inserts_nodup`（往不含 `a` 的无重复表里插 `a`，各位置互不相同）、
`eraseFirst_inserts`（插进去再抹掉首个 `a` 回到原表）、`nodup_flatMap_of_disjoint`
（块两两不交时 `flatMap` 保 `Nodup`）拼出 `permsOf_nodup`；`allMasks_nodup` 对
长度归纳；`signedOrbit_nodup` 用首分量判块间不交，`signedOrbit_exact` 于是给出
“长度 = `n! · 2^n` 且 `Nodup`”——`n! · 2^n` 是精确计数，不再是上限。编号
（factoradic 排名 / odometer 游标）与候选的对应函数由 `WSPGaugeIndex` 补上并
推进到字典序：`unrank` 按 `r / (n-1)!` 选首位、余数递归，`unrank_perm` 证界内
编号返回真置换，`unrank_inj` 证 `rank < n!` 时单射，`permAt` + `maskBits`
（`maskBits_getElem?` 证第 `i` 位就是 `(mask >> i) & 1`）用 `mem_signedOrbit` 的
“排列 ∧ 长度”判据把 `(置换, 掩码)` 落回 `signedOrbit`（`permAt_mem_signedOrbit`）。
顺序也已闭合：`unrank_zero` / `permAt_lex_strict` 证编号越大字典序越靠后，
`permAt_surjective` / `permAt_enumerates_lex` 证编号覆盖全部排列，所以第 `r` 个
恰好是字典序第 `r` 个；`permsOf` 的插入法顺序只用于计数。掩码侧由
`maskBits_succ` + `range_two_mul_flatMap` 对齐 `allMasks` 的递归展开，得到
`allMasks_eq_map_maskBits`（低位在表头、`false` 在 `true` 前）；
`maskBits_image_nodup` / `maskBits_inj` / `maskBits_mem_allMasks` /
`maskBits_surjective` 给出界内掩码与长度 `n` 布尔表的双射。于是
`signedCandidate n index = (permAt n (index / 2^n), maskBits n (index % 2^n))`
把 Rust `signed_permutation_at` 的高位 / 低位拆分抬成模型，三条
`signedCandidate_{mem_signedOrbit,inj,surjective}` 合成
`signedCandidate_bijective`：`0..n!·2^n-1` 与 `signedOrbit (range n)` 一一对应。
满射计数带 `Classical.choice`，可执行的 `unrank` / `permAt` / `maskBits` /
`signedCandidate` 仍 choice-free。
Rust `factoradic_unrank_matches_lean_model_at_small_sizes` 用 Lean `#eval permAt`
生成的 37 个向量（3、4 行全部编号 + 5 行抽样）逐位断言 `permutation_at` 命中；
`factoradic_unrank_is_strictly_lexicographic` 在 `0..=8` 行穷举全部编号，断言
严格递增且 `next_permutation` 正好走到下一个编号；
`factoradic_rank_round_trips_at_small_sizes` 在同一范围断言
`permutation_rank(permutation_at(rows, rank)) == rank`；
`mask_bits_enumerates_all_masks_recursively` 在 `0..=12` 行用独立递归构造复算
`allMasks` 并逐位比对符号表；
`signed_candidate_index_round_trips_at_small_sizes` 在 `0..=6` 行由
`permutation_rank` 与掩码重建 `rank · 2^n + mask == index`；
`signed_permutation_cursor_matches_index_at_seven_rows` 在 `0..=7` 行边枚举边
比对生产游标与 `signed_permutation_at`，不物化 7 行 `645_120` 个候选。
编号到真实 `Layer` 的桥接由 `WSPGaugeCandidate` 补上：`signedLayer` 按 `p r`
取源行、按 `signs r` 决定整行取反，`candidateLayer` 用 `signedCandidate` 两段
实例化；`candidateLayer_mem_layerCandidates` 证每个界内编号都落在
`signedOrbit (range rows)` 的物化像里，`signedLayer_keyShape` /
`layerCandidates_keyShape` 证任意候选层与本层层键等长（`KeyLengthShape`），
逐层过滤的等长前提因此对真实候选成立。两条主定理只有 `[propext, Quot.sound]`，
无 `Classical.choice`；`candidateLayer_zero` 证编号 0 在 `w` / `b` / `s` 长度一致
时就是原层，`layerCandidates_length` 证物化候选表仍恰有 `rows!·2^rows` 个元素；
`mem_layerCandidates` 给出候选表的双向成员刻画；`candidateLayer_w_decomp` +
`candidate_first_row_filter` 把首行预筛实例化到真实候选。Rust 锚点 `candidate_layer_gather_matches_production_transform` 在 3/4/5 行
层上按 `perm` / `signs` 独立物化候选层，与生产 `signed_permutation_layer` 逐位
对拍；`signed_candidate_zero_is_the_identity_transform` 核对编号 0 的恒等变换。

`WSPGaugePrefilter` 把 `choices_at_min_layer_key` 的两段过滤抬成集合语义：
`FullKeyMin l i` 是整条层键的 argmin，`FirstRowMin l i` 是带符号首行键的 argmin；
`fullKeyMin_implies_firstRowMin` 用 `candidate_first_row_filter` 证明首行预筛不会
丢掉全键最小元，`keptByLayerFilter_iff_fullKeyMin` 把“首行预筛通过 ∧ 整键最小”
精确化成 `FullKeyMin`；`candidateKeys` / `candidateKeys_equal_length` 把候选键表
接到 `exists_argmin`，`exists_fullKeyMin` / `exists_firstRowMin` 证过滤不会剪空。
这些定理仍只有 `[propext, Quot.sound]`，无 `Classical.choice`；首行预筛的谓词
语义已建模，接进扫描见后面的 `WSPGaugeFilterScan`。

`WSPGaugeChoice` 把计算出的最小值接到同一套候选编号：`KeyLt_iff_lt` 对齐
`KeyLt` 与 `List Int` 的 `<`，`keyLtBool` 用 `decide` 给出可执行比较；
`keyMin?` / `candidateMinKey` 是不带 choice 的最小键计算，
`candidateMinKey_isLayerLowerBound` 证它是 `candidateKeys` 的层内下界，
`candidateMinKey_prunes` 把它代入 `layer_lower_bound_excludes_full_key`，对应
Rust `min_layer_key` 的剪枝；`keptByMinKey` 按层键等于最小值收集编号，
`keptByMinKey_iff_fullKeyMin` 证其成员恰为 `FullKeyMin`，
`keptByMinKey_subset_firstRowMin` 证这些候选全部通过首行预筛。主定理仍为
`[propext, Quot.sound]`，无 `Classical.choice`；`keptByMinKey` 建模的是集合结果，
其一遍扫描实现由 `WSPGaugeScan` 覆盖。

`WSPGaugeScan` 把 `choices_at_min_layer_key` 的 best/kept 循环抬成从左到右的
扫描：`scanChoices` 维护当前最小键 `best` 和达到它的编号表 `kept`，`ScanInv` /
`scanChoices_inv` 是循环不变量，`scanChoices_kept_iff_key` 证扫描结束时 `kept`
恰是键等于 `best` 的候选，`scanChoices_best_eq_candidateMinKey` 把 `best` 接到
`candidateMinKey`，`scanChoices_kept_iff_fullKeyMin` 得到 `kept` 恰是
`FullKeyMin` 集合；`exists_scanChoices_best_and_kept_fullKeyMin` 去掉预给 `best`
的前提，直接给出扫描结果的存在版。`range_nodup_choiceFree` 避开库中
`List.nodup_range` 的 `Classical.choice`；主定理仍只有 `[propext, Quot.sound]`。
边界：`scanChoices` 本身不含首行预筛分支；预筛分支由下一段
`WSPGaugeFilterScan` 接上。

`WSPGaugeFilterScan` 把首行预筛接进扫描：`firstRowKey` 是候选带符号首行键，
`firstRowKeys` / `firstRowMinKey` 是候选首行键表与表上最小值（choice-free），
`firstRowAllowed` 是“界内且首行键等于最小值”的 allowed 表；
`firstRowMin_strict_of_not` 证 `FirstRowMin l i` 且 `¬ FirstRowMin l j` 时 `i` 的
首行键严格小于 `j`，再用 `candidate_first_row_filter` 得整条层键也严格更小，
所以被预筛丢掉的候选不可能达到最小层键。`filteredIndices` 把预筛写成
`List.filter allowed` 后交给 `scanChoices`；`scanChoices_filtered_inv` /
`scanChoices_filtered_kept_iff_key` 保持扫描不变量与 `kept` 精确性，
`scanChoices_filtered_kept_iff_fullKeyMin` 在 `allowed ↔ FirstRowMin` 下证
`kept ↔ FullKeyMin`，`firstRowAllowed_iff_firstRowMin` 把具体 allowed 表接到
`FirstRowMin`，`scanChoices_with_firstRowPrefilter_kept_iff_fullKeyMin` /
`exists_scanChoices_with_firstRowPrefilter_best_and_kept_fullKeyMin` 给出最终结果。
边界：`filteredIndices` 是“先过滤再扫描”，Rust 是在同一遍循环里跳过
`allowed=false`，成员结果相同、代价映射未建模；allowed 的最小值按候选首行键表
枚举，行键表压缩由下一段 `WSPGaugeRowTable` 接上，内联循环由再下一段
`WSPGaugeInlineScan` 接上。主定理仍只有 `[propext, Quot.sound]`，无
`Classical.choice`。

`WSPGaugeRowTable` 证明 `rows × 2` 行键表压缩与候选首行键表等价：`rowKey` /
`rowKeys` 是单行带符号键与全部行/符号键；`rowIndex n r s` 给出首行恰为 `r`、符号
恰为 `s` 的显式编号 `r * (n-1)! * 2^n + mask`，`permAt_mul_fact_head` 用
`unrank_cons` 直接算 `permAt` 首项，`candidatePerm_rowIndex` /
`candidateSigns_rowIndex` 证编号落在该行与该符号上。`exists_candidate_rowKey` /
`firstRowKey_mem_rowKeys` 证两张表互相包含，`firstRowMinKey_eq_rowMinKey` 由
`KeyLt.trichotomy` 得最小值相同；`rowAllowed` 用行表最小值定义 allowed 表，
`rowAllowed_iff_firstRowMin` 接到 `FirstRowMin`。后续补下标算术：
`rowKeys_getElem?` 证行键表在 `r * 2 + sign` 位置恰是 `rowKey l r s`，
`rowAllowedTable` 是 Rust `allowed` 的行表版本，`rowAllowedTable_getElem?` 证
该表在下标处取值正是 `rowAllowedAt`，`rowAllowed_eq_table_lookup` 最终把
`rowAllowed l i` 对到 `allowed[perm[0] * 2 + usize::from(signs[0])]`。
主定理仍只有 `[propext, Quot.sound]`，无 `Classical.choice`。

`WSPGaugeInlineScan` 补上 Rust 字面的一遍循环：`scanChoicesAllowed` 先查
`allowed`，false 直接跳过，true 再走 best/kept 分支；`scanChoicesAllowed_eq_filter`
对任意初始状态证它等于对 `List.filter allowed xs` 调 `scanChoices`；
`scanChoicesAllowed_rowAllowed_eq_filtered` 把行表 allowed 接到 `filteredIndices`
版结果，`scanChoicesAllowed_with_rowPrefilter_kept_iff_fullKeyMin` 与存在版给出
内联扫描的 `kept ↔ FullKeyMin`。`choicesAtMinLayerKey` 按 Rust 返回
`(kept, skipped)`，`choicesAtMinLayerKey_skipped` 证
`skipped = count - kept.length`，并明确它包含“通过预筛但键非最小”的候选；
`choicesAtMinLayerKey_zero_rows` 对齐 Rust `rows == 0 || count == 0` 的早退：
`rows = 0` 时直接返回全部候选，`candidateCount` 恒正使 `count == 0` 不可达；
`scanChoicesAllowedBounded` 建模单层扫描预算，
`scanChoicesAllowedBounded_eq_none_iff` 证超预算返回 `none` 且没有部分结果。
边界：`search` 的累计扫描预算、节点预算与剪枝状态转移仍未建模；主定理为
`[propext, Quot.sound]`，无 `Classical.choice`。

`WSPGaugeFullKey` 把 Rust `layer_key` 的 f32 尾部显式抽出来：
`LayerKeyTail` 依次带 `scales` 位模式、`bias_f32` 位模式与 `resid`，
`fullLayerKey l t = layerKey l ++ t.toKey`。`fullLayerKey_prefix` 证前缀就是
`layerKey l`，`fullLayerKey_lt_of_layerKey_lt` 证前缀严格更小时尾部任意，
`fullLayerKey_lt_iff` 给出“前缀更小，或前缀相等且尾部更小”的完整分解，
`fullLayerKey_eq_iff` 给出相等分解。`LayerKeyTail.toKey_inj` 在三段长度对齐时把
`toKey` 拆回 `scaleBits` / `biasF32Bits` / `resid`；`fullLayerKey_inj_with_tail`
进一步证明：形状合法、`scaleBits` 正好编码 `s`、`bias_f32` 位数相同时，完整层键
相等可同时恢复整层与尾部，`bias_f32` 与残差因此是层键里可判别的字段。f32 尾部
只在三值前缀完全相等的平局里参与，实际位模式取值由 Rust 测试
`layer_key_splits_into_trit_prefix_and_f32_tail` 锚定。主定理为
`[propext, Quot.sound]`，无 `Classical.choice`。

`WSPGaugeFullKeyScan` 把完整键接回 `choicesAtMinLayerKey`：`FullKeyMinWithTail`
用 `fullLayerKey` 定义完整键层内最小元；`candidateLayer_key_length_eq` 证同层
候选前缀等长；`fullKeyMinWithTail_iff_fullKeyMin` 证尾部逐位相同时完整键
argmin ⇔ 前缀 argmin；`choicesAtMinLayerKey_kept_iff_fullKeyMinWithTail` 与
存在版把 `kept` 接到完整键语义。这覆盖 `normalize` 之后的普通网；非归一化网的
尾部随行置换变化，不在覆盖范围。主定理为 `[propext, Quot.sound]`，无
`Classical.choice`。

`WSPCanonicalSearch` 抽出 `search` 的控制骨架：`SearchTree` 的叶子带键，内部节点
带该子树全部叶子的下界 `lower`；`Sound` 要求每个 `lower` 不被子树任何叶子严格
小于；`visit` 在 incumbent 严格小于 `lower` 时剪掉整棵子树，否则先左后右访问，
叶子处用 `keyLtBool` 更新 `best`。`visit_sound` 证从任意可靠的
`BestSound best seen` 出发，访问后仍是 `seen ++ leaves` 上的可靠 incumbent；
`visit_some` 证已有 incumbent 时不会静默返回 `none`；`visit_none_mem` /
`visit_none_no_beat` 证从空 incumbent 出发返回的 `b` 是叶子且树中没有键严格小于
`b`。`ofKeys` 把同层候选键表铺成右倾搜索树，`sound_ofKeys` 用 `IsLayerLowerBound` 构造 `Sound`，`visit_ofKeys_no_beat` 给出该层候选中的最小元。`Sound` 的下界证书在真实搜索里由 `WSPCanonicalKey` 的前缀单调性、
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

`WSPCanonicalLayerSearch` 把 `search` 的逐层状态转移变成可执行枚举：`keysAtMin`
用 `keyMin?` 算最小值并保留全部并列最小候选；`allPaths` 是每层任选一个候选的
全部完整路径，`layerPaths` 是每层只从 `keysAtMin` 取候选的全部路径。
`keysAtMin_subset` / `keysAtMin_min` 证保留候选属于本层且本层没有更小键；
`layerPaths_pathArgmin` 证每条保留路径逐层都是 argmin；
`layerPaths_mem_global_min` 证它不被 `allPaths` 中任何完整路径严格击败；
`exists_layerPaths` / `exists_layerPaths_global_min` 证各层非空时路径表非空，并
存在一条逐层 argmin 且全局最小的路径。边界：`levels` 仍是抽象逐层候选键表，下一层
候选随上一层选择改变、`Net`/`dedup`/`stats` 与累计预算未进入模型。主定理为
`[propext, Quot.sound]`，无 `Classical.choice`。

`WSPCanonicalStateSearch` 把“下一层候选依赖上一层选择”显式参数化：
`pathsFrom step finish n s` 按 `step` 任选分支走 `n` 步；`minBranches step s`
只保留本步最小层键的分支；`layerPathsFrom` 每步只走 `minBranches`。
`layerPathsFrom_subset_paths` 证过滤路径仍是完整路径；`minBranches_best` 证本步
非空时至少留下一个最小分支，且本步没有分支的层键严格小于它。具体实例
`layerBranches` 的分支键是 `layerKey (candidateLayer l i)`，子状态是
`candidateNextLayer L1 l i :: post`（丢掉当前已处理层）；
`layerBranches_child_length` 证每步层数减一，因此递归与 Rust `search(layer+1)`
的逐层推进一致；
`layerBranches_keys` 证分支键表恰是 `candidateKeys l`，
`layerBranches_uniform_of_shape` 在层形状合法时证分支键等长。`Live` / `live_paths` /
`live_layerPathsFrom` 证每步有分支时路径表不空；`exists_layerPath_not_lt` 证任一条
完整路径都被某条保留路径严格更小或不被它更大；`exists_layerPath_global_min` 在
不变量保住分支、且不变量状态的分支键等长时，在保留子树中再取一次最小，得到不被
任何完整路径严格击败的保留路径。`LayerShaped` / `StateShaped` 写成形状不变量，
`candidateLayer_shaped` / `candidateNextLayer_shaped` 证候选与列动作都保住它，
`live_layerBranches` 证层数足够时状态机是活的，`layerBranches_exists_global_min`
给出真实层栈上的全局最小实例，`layerBranches_min_eq` 进一步证过滤搜索的 `keyMin?`
等于全路径的 `keyMin?`。`KeyLt.trichotomy_total` 提供无长度前提的三分。
`removePair` / `dedupBranches` 把 Rust `search` 的兄弟去重抽成按
`(分支键, 子状态键)` 保留第一次出现；`exists_mem_dedupBranches` 证被去掉的分支都
有同键保留分支，`dedupPathsFrom` 是去重后的路径表，`exists_dedupPath_value_eq` 与
`keyMin?_dedupPaths_eq_layerPaths` 在“子状态键相等蕴含子树路径集合相同”的同余前提
（`hcong`）下证去重不改变每条路径的值与最小键；`dedupBranches_ne_nil` /
`live_dedupPathsFrom` 证去重不剪空，`dedupBranches_length_le` /
`dedupBranches_length_add_dropped` 把长度差接到 `stats.deduped`，
`dedupBranches_pairs_nodup` / `mem_pair_dedupBranches` 证去重后的 pair 表无重复且
成员集合与输入相同，`removePair_eq_self_of_not_mem_pair` /
`dedupBranches_eq_self_of_pairs_nodup` / `dedupBranches_idem` 证无重复时删除与去重
都是恒等、且去重幂等，`filteredAt` / `dedupedAt` / `keptAt` 与
`filtered_add_deduped_add_kept` 给出单节点 `扫描 = 过滤 + 去重 + 展开` 的计数守恒
（对应 Rust `stats.scanned` / `filtered` / `deduped` 与子节点数），
`scannedTotal` / `filteredTotal` / `dedupedTotal` / `keptTotal` 与
`scannedTotal_eq_sum` 把同一守恒沿过滤搜索树累加，`keyCostTree` /
`scanWork_keyCostTree` / `walk_keyCostTree_contract` 把累计扫描量接成
`BudgetPair.CostTree` 的 `scanWork`，并证 `BudgetPair.walk` 成功当且仅当扫描预算
覆盖 `scannedTotal`（另需节点预算）；`keys_keyCostTree` / `keys_keyCostTree_nil`
证树叶键表恰是去重路径的拼接键，`walk_keyCostTree_keys` /
`walk_keyCostTree_min` / `exists_walk_keyCostTree_min` 证有界 `walk` 返回的
`keyMin?` 仍是过滤搜索的最小键，
`keyMin?_dedupPaths_eq_layerPaths_of_injective`
在 `key` 单射时直接消掉 `hcong`。边界：`key` 是抽象代表元，这一段只给抽象层
结论；真实 `net_key` 的单射见下段。`Net` 的 `stats` 与累计预算未进入模型。
主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。

`WSPCanonicalNetKey` 把 `net_key` 单射从 Rust 注释变成 Lean 定理：
`map_toInt_inj` / `weightKey_inj_aux` 证行主序权重键在等宽行上单射，
`layerKey_inj_of_shaped` 证形状合法的两层骨架键相等即 `rows`/`cols`/`w`/`b`
相等，`scaleKeys_inj` 证 `s` 的分子/分母编码单射，
`fullLayerKey_inj_of_shaped` / `netKey_inj_of_state_shaped` 把单射抬到完整层键与
整网键；`layerBranches_dedup_min_eq` 据此消掉 `hcong`，证 `net_key` 去重不改变
过滤搜索最小键；`walk_keyCostTree_none_iff` 证预算不足恰好 `none`，
`layerBranches_walk_min_all` 证有界 `walk` 的最小键等于全候选路径最小键；
`layerBranches_walk_searchBest_key` 把预算成功返回的 `keyMin?` 与 `searchBest`
的选中键接在同一个等式上。
`concatKeys_map_append_tail_lt_iff` 证逐块同尾拼接保持 `KeyLt`，
`netKey_eq_concatKeys_append_tail_of_uniform` 把同尾整网键展开成逐块拼接，
`netKey_lt_iff_skeleton_lt_of_uniform` 在“同尾 + 逐位层键等长”下证整网键的
严格序等价于骨架键拼接的严格序。`layerDims` / `StateDimsEq` 记录逐位维度，
`layerBranches_child_dims` 证候选分支保维度，
`layerBranches_blockLengths_eq_of_dims` / `layerBranches_blockLengths_getD`
据此推出逐位块长相等，`layerBranches_path_blocks_lt_iff` 把真实路径的逐位
等长前提消掉。`fullPathsFrom` / `layerFullBranches` / `layerFinishFull`
建立携带 `(骨架块, scale 尾)` 的路径模型，`mem_pathsFrom_of_mem_fullPathsFrom`
把骨架投影映回 `pathsFrom`；`concatKeys_map_pair_append_lt_iff` /
`layerFullPaths_lt_iff` 在逐位块长与逐位尾相等时证完整键序 = 骨架序。
`LayerUniformScale` / `StateUniformScale` 与 `candidateLayer_uniform` /
`candidateNextLayer_uniform` 把均匀 scale 保持到候选分支，
`layerFinishFull_snd_eq_of_dims_uniform` 证叶子尾相同，
`layerFullPaths_tail_eq_of_dims_uniform` 再沿完整路径归纳到叶子，
`layerFullPaths_lt_iff_of_uniform` 因此给出真实路径 `(骨架 ++ 尾)` 与骨架的
整串序等价，块长与尾相等均不再是外部前提。`unitScaleLayer` 把
`normalize_rules` 的 scale 后置条件建模为每层 `s = replicate rows 1`；
`setOnes` / `setScalesOneLayer` 逐行改 1，`scaleRulesUpTo` 是对应的
`setScale` 规则序列，`scaleRulesUpTo_eq_unitScale` 证它执行完恰好得到
`unitScaleLayer`；`stateUniformScale_unitScale` 证任意层表逐层归一后自动
`StateUniformScale 1`，`layerFullPaths_lt_iff_unitScale` 不再要求入口假设。
结构规则的保持已抬到规则级：`swapTwo_replicate` / `swapTwoAt_replicate` 证
全相同列表的相邻交换仍是原列表，`Layer.swapRowsAdj_uniform` 等六个层引理与
`swapAdjacentAt_uniform` / `swapAdjacentRowAt_uniform` / `negateRowAt_uniform`
证取反/换位不破坏均匀 scale；`Layer.setScale_uniform` / `setScaleAt_uniform`
证覆盖成 `q` 仍均匀为 `q`。`RulePreservesUniform` 静态化条件，
`gaugeRule_apply_uniform` 证单条规则保持，`applyRules_uniform` 沿规则表归纳，
`scaleRulesUpTo_preserves` 证逐行 scale 序列满足它。逐层交错用 `PrefixUniform`
记录“前 `k` 层已均匀”：`prefixUniform_swapAdjacentAt` /
`prefixUniform_swapAdjacentRowAt` / `prefixUniform_negateRowAt` 证第 `k` 层
结构规则只改本层行与下一层列，下一层列不碰 `s`，故 `pre ++ [l]` 前缀保持
均匀；`structuralRules_prefixUniform` 沿同层规则表归纳，
`scaleThenStructural_prefixUniform` 把“本层 scale 归一 + 同层结构规则”合成
一个块，块后前缀多一层且均匀为 1。`applyRules_append` 给递归拼接提供复合律；
`swapAdjacentAt_length` / `swapAdjacentRowAt_length` / `negateRowAt_length` /
`setScaleAt_length` / `GaugeRule.apply_layers_length` /
`applyRules_layers_length` 证规则不改层数；`swapAdjacentAt_rows` /
`swapAdjacentRowAt_rows` / `negateRowAt_rows` / `setScaleAt_rows` 证规则不改
各层 `rows`，`GaugeRule.apply_rows` / `applyRules_rows` 抬到任意规则表，
给递归的后继层 `rows` 表提供不变量；
`Layer.swapRowsAdj_shaped` / `swapRowsAtAdj_shaped` / `swapColsAdj_shaped` /
`negateRowAt_shaped` 证结构规则保住 `LayerShaped`，`swapAdjacentAt_shaped` /
`swapAdjacentRowAt_shaped` / `negateRowAt_shaped` 再抬到 `StateShaped`，
`structuralRules_shaped` 证同层结构规则表整体保形状；
`stateShaped_unitScaleAt_head` 单独覆盖当前层 scale 归一后的整栈形状。
`normalizeRuleListRows` 按各层 `rows` 表递归生成 `[scaleRulesUpTo k rows] ++
struct k`，最后一层只做 scale；`normalizeRuleListRows_prefixUniform` 对任意
逐层结构规则表把前缀均匀从 `k` 推到 `k + L.length`，递归步用
`take (k+1)` / `drop (k+1)` 拆出新前缀与后缀，并用 `applyRules_rows` 把后缀
`rows` 表接回 `ih`。取空前缀、`k = 0` 得
`normalizeRuleListRows_stateUniform`：任意形状良好的层表经完整递归表归一后
整栈 scale 全为 1。
`firstNonzero` 逐行先看权重后看偏置，`negateRows` 选出首个非零为 `False`
的行，`negateRulesFor` 生成该层 `NegateRow` 表并证成员只能是
`negateRow k row`。`structuralRulesFor` 把一层规则表写成
`negateRulesFor l k ++ swaps.map (swapAdjacentRow k)`，
`structuralRulesFor_allowed` 证每条成员都在该层允许的三种结构规则内；
`structuralRuleTable` 按层表逐层取表，`structuralRuleTable_allowed` 给整张
逐层表的前提，`normalizeRuleListRows_stateUniform_rustShape` 直接把这一类
Rust 形状规则表代入递归定理。
范围区分：scale 均匀性对 `swaps` 的具体内容不敏感，定理对任意
`swaps : Nat → List Nat` 成立，Rust 冒泡 pass 的真实换位序列无需在 Lean
里重新生成也自动被覆盖。行序规范形已推进到可执行比较器 + 具体排序排列 +
不动点：`WSPGaugeRowSort` 的 `RowKeyLe` / `rowKeyLeBool` 把 `row_key` 字典序
做成 choice-free 的 Bool 比较（`rowKeyLeBool_eq_true_iff`、`rowKeyLe_trans` /
`rowKeyLe_total`），`rowOrder` 用 `List.mergeSort` 给出排列，
`sortLayer_sorted` 证 `SortedRowKeys (sortLayer l)`（逐对序），
`sortedRowKeys_iff_adjacent` 把它与 Rust oracle 测试检查的“相邻行键非降”
接上，`sortLayer_eq_applySwaps` 把该排列实现成具体相邻换位序列，
`structuralRulesFor_target_sorted` 再把“取反 + swap”的单层结构块接到真实
`GaugeRule` 执行后的目标层。`rowKey_eq_row` 证等键行在均匀 scale 下完全
相同，`sortLayer_shaped` / `sortLayer_uniform` 证排序保持形状与均匀 scale，
`rowOrder_sortLayer` / `sortLayer_idem` 证
`sortLayer (sortLayer l) = sortLayer l`，即行序规范形是排序的不动点，对应
Rust `normalize_is_idempotent_on_random_nets` 的行序部分；
`normalizeLayer_target_sorted` 进一步把“逐行 `setScale` 到 1 + 取反 +
`sortSwaps` 换位”的整层块一次执行后的目标层证成
`sortLayer ((unitScaleLayer l).applyNegs (negateRows (unitScaleLayer l)))`，
且同时满足 `SortedRowKeys` 与 `LayerUniformScale 1`；
`normalizeLayerStep_safe_forward` 进一步证明同一整层块 `RulesSafeL` 且保持整网
前向输出逐位不变。状态依赖多层也已闭合：`layerNormalizeSwaps` 依据当前层取反
后的行序生成换位，`layerNormalizeNext` 对下一层做列取反 + 列换位，
`normalizeLayersStateful` / `normalizeRuleListStateful` 用“已处理前缀 `pre` +
当前层 + 剩余层”递归，`normalizeRuleListStateful_layers` 证执行后的层表精确
等于语义模型，`normalizeRuleListStateful_safeL` 证整体 `RulesSafeL`，
`normalizeRulesStateful_forward_eq` 把整表前向不变接上。规范形也已抬到整表：
`layerNormalizeTarget_sorted` / `_uniform` 证单层目标层无条件有序且 scale 全 1，
`normalizeLayersStateful_sortedExceptLast` / `normalizeLayers_uniform` 证语义
normalize 的隐藏层全部有序、所有层 scale 全 1，
`normalizeRulesStateful_target_sorted` 把它接到真实规则执行后的层表。端到端
`normalize` 也已建模：`foldl_seq_apply` / `foldSeqRules_apply` 证左嵌套 `Seq`
折叠等价于按表执行，`normalizeNet_layers` 证 `normalizeNet` 的层表精确等于
`normalizeLayers`，`normalizeNet_forward` 证前向逐位不变，
`normalizeNet_target_sorted` 给隐藏层有序与全层 scale 为 1。单条规则的 `Safe`
也接上了：`foldl_seq_safe` / `rulesSafeL_foldSeqRules_safe` 把 `RulesSafeL`
传到左嵌套 `seq`，`normalizeNet_rule_safe` 给出 Rust `normalize_rule` 返回规则
上的 `Safe`。排序唯一性已闭合：`rowKeyLe_antisymm` 给行键序反对称，
`applySwaps_perm` / `_uniform` / `_shaped` 证整行换位是排列且保持均匀 scale
与形状，`rowKey_eq_row_cross` / `layer_eq_of_rowKeys_eq` 把“行键表相同 +
形状/均匀 scale”推到层相等，`rowKeys_sortLayer` / `rowKeys_applySwaps_perm`
接上行键表排列，最终 `applySwaps_eq_sortLayer_of_sorted` 证任意把行排成
`SortedRowKeys` 的整行换位结果都等于 `sortLayer`。因此 Rust 冒泡排序的**结果**
与 Lean `mergeSort` 已一致；`layerNormalize_swaps_eq_target` 进一步把它接到
真实单层 normalize：置 1 + 取反后的层，任意排成 `SortedRowKeys` 的换位结果
都等于 `layerNormalizeTarget`。冒泡循环本身也已建模（`WSPGaugeBubble`）：
`goSplit` / `sort` 复刻 Rust 外层 pass 与内层相邻比较交换，`sort_sorted` 只假设
`le` 自反、传递、全序即证输出有序，实例化 `rowKeyLeBool` 得 `sortKeys_sorted`；
层上 `keyedRows` 把行键与行号配对，`bubbleOrder` 是冒泡产生的行号排列，
`bubbleSortLayer` 按该排列重排整行，`rowKeys_applySwaps` 证行键表与整行换位
交换，`bubbleSortLayer_sorted` 给出 `SortedRowKeys`，
`bubbleSortLayer_eq_sortLayer` 再由唯一性落到 `sortLayer`。Rust 真实循环也已
逐字建模（`WSPGaugeBubbleRust`）：`rustStep` / `rustPass` / `rustBubbleOrder`
直接带 `keys` 与 `order` 数组，`rustBubbleKeys_perm` 证它只是重排；
`rustScan` 把内层展开成携带较大者的扫描，`rustScan_map` 与
`rustPass_zero_eq_pass_of_nonempty` 证单个 pass 的键序列正好是 `Bubble.pass`；
`rustPass_append_suffix_pass` / `foldl_rustPass_append_shift` 固定已排好的
后缀，`rustBubbleFrom_map` 对任意初始 `order` 归纳出整个外层折叠 =
`Bubble.sort`，最终 `rustBubbleKeys_eq_sortKeys` 对任意行键表给出
`rustBubbleKeys keys = sortKeys keys`。配对版 `rustBubbleFrom_keyed` /
`rustBubbleOrder_keyed` 把 `(行键, 行号)` 一起排序，
`rustBubbleOrder_eq_bubbleOrder` 进一步证任意层上
`rustBubbleOrder (rowKeys l) = bubbleOrder l`，最终 `order` 数组与 Lean 冒泡
排列逐项相等；`applySwaps_rustBubbleOrder` 让 `permSwapsAux` 序列作用在
`range rows` 上回到同一 `order`。`sortExec_eq_sort` 仍给内核 `decide` 提供
显式燃料，`rustBubbleKeys_eq_sortKeysExec_small` 在长度 ≤ 4、字母表
`{[], [-1], [0], [1]}` 的全部 341 个行键表上保留独立有限证书。
逐 step / pass 的键序列、最终键表与最终 `order` 数组已全域对齐。
`rustBubbleSwaps_ne_permSwapsAux` 用三行降序键表 `[[1], [0], [-1]]` 证明两套
相邻换位串**不相等**：Rust 为 `[0, 1, 0]`，`permSwapsAux` 为 `[1, 0, 1]`，
但最终 `order` 都是 `[2, 1, 0]`。序列级相等因此不是待证缺口，而是已登记的
负结果；共同可对拍的不变量是最终排列。
`Safe` 与 Rust `GaugeRule::check` **不是**逐位等价：
`Safe` 允许相邻层只有 1 行/1 列，而 Rust `patch` 的 `require_cols(..., 2)` 与
`Edit::SwapRows` 会拒绝。新增 `WSPGaugeRuleCheck.SafeChecked` 显式补上边界：
`SwapAdjacent` 需 `2 ≤ L0.rows` 且 `2 ≤ L1.cols`，`SwapAdjacentRow` 需
`row + 1 < L0.rows` 且 `row + 2 ≤ L1.cols`，`NegateRow` 需 `row < L1.cols`，
`SetScale` 需层存在且 `row < L0.rows`；`safeChecked_safe` 证加强版仍推出原
`Safe`，`safeChecked_forward_eq` 直接复用前向不变性。
`safe_swapAdjacent_1x1` / `not_safeChecked_swapAdjacent_1x1` 与
`safe_swapAdjacentRow_1x1` / `not_safeChecked_swapAdjacentRow_1x1` 在 `1×1`
层栈上机器检查地复现原负结果；Rust
`gauge_check_bounds::swap_adjacent_check_needs_two_rows_and_cols` 用同一组形状锚定
`check` 的接受/拒绝。原 `Safe` 保持较弱口径，候选规则序列尚未整体切换到
`SafeChecked`。
Rust `normalize_sorts_hidden_rows_and_flips_first_nonzero` 用 oracle 测试锚定
该性质（隐藏层行键升序、首个非零不再为 Neg），
`normalize_is_idempotent_on_random_nets` 进一步断言第二次 normalize 不再改写。
Rust
`normalize_rules_are_blocked_by_layer_and_phase` 锚定规则表的逐层分块
顺序（每层先 scale，再取反，最后换位；输出层只有 scale），对应
`normalizeRuleListRows` 的拼接形状；`first_nonzero` 的取反选择与规则形状
已经建模。Rust
`normalize_rules_only_use_uniform_preserving_edits` 检查生成表确实只含
`SetScale 1`、`NegateRow` 与 `SwapAdjacentRow`，并断言结构规则只落在隐藏层。
Rust `layer_key_tail_is_constant_for_normalized_networks` 断言 normalize 后
每层 scale 全为 1。
边界：`netKey` 只覆盖 Lean `Layer` 字段，`bias_f32` / 残差仍由
`WSPGaugeFullKey` 尾部模型锚定；端到端逐网相等仍靠 Rust oracle 测试。
主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。

`WSPGaugeRule` 再补置换半条与单行符号半条：`Layer.applySwaps` 依次做整行换位，
`applySwaps_eq_signedLayer_false` 证长度一致时换位结果就是
`p = applySwaps idxs (range rows)` 的无符号候选层，
`exists_applySwaps_eq_signedLayer_false` 把任意 `List.Perm p (range rows)` 变成
具体换位组；`negateRowAt_eq_signedLayer_single` 证单行 `negate-row` 恰好是恒等置换、
只在该行置符号位的候选层，`negateRowAt_signedLayer` 把任意候选层的单行取反化成
符号位翻转，`applyNegs_eq_signedLayer` 把任意一串取反化成符号位折叠，
`applySwaps_applyNegs_eq_signedLayer_false` 把换位与取反拼成同一个候选层；
`exists_applyNegs_eq_signedLayer` 与 `exists_applySwaps_applyNegs_eq_signedLayer`
进一步证明任意 `signs`、任意 `List.Perm p (range rows)` 都存在具体的取反、换位
序列。这些定理都只有 `[propext, Quot.sound]`，无 `Classical.choice`。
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
`[propext, Quot.sound]`。
`WSPGaugeRuleSafe` 补上 `Safe` 前提：`Shape l L1` 给目标层与下一层行长约束，
`shape_swap` / `shape_negate` 保持形状，`swapRule_safe` / `negateRule_safe` 落到单条
`GaugeRule.Safe`；`RulesSafeL` 逐条推进层表，`swapRules_safeL` / `negRules_safeL`
证两段序列分别安全，`fold_swap_shape` 给换位后的下一层形状，
`rulesSafeL_append_intro` 拼接，`candidateRules_safeL` 合成完整候选规则列表的安全；
`rulesSafeL_forward_eq` / `candidateRules_forward_eq` 接 `GaugeRule.forward_eq` 得整网
前向输出逐位不变；`candidateRules_apply_target_and_forward_eq` 再把目标层 =
`candidateLayer` 与前向不变合成一条结论（另需 `l.s` 与 `rows` 等长）。normalize
侧补了逐块安全：`setScaleOne_safe` / `scaleRulesUpTo_safe` 证 scale 块安全，
`negateRows_lt` / `negateRulesFor_safeL` 证取反块安全，
`fold_negate_shape` / `applyNegs_rows` 给取反后的形状与行数，
`structuralRulesFor_safeL` 把“取反 + 任意有界相邻换位”整块接到 `RulesSafeL`，
`scaleRulesUpTo_forward_eq` / `structuralRulesFor_forward_eq` 再给两块各自保持
任意输入上的前向输出。Rust `normalize_rules_check_before_apply_on_evolving_net`
逐条在 evolving scratch 上先 `check` 再 `apply`，并断言整串执行后前向不变。
边界：逐层块已闭合到 `scaleThenStruct_safeL_stackShaped`（先 scale、再任意
有界结构表，整体 `RulesSafeL` 且保持 `StackShaped`）；整条递归
`normalizeRuleListRows` 也已闭合：`applyRules_struct_prefix` 证结构块只改
当前两层而尾部 `rest` 原样保留，`normalizeRuleListRows_safeL_stackShaped`
用 `orig` / `cur` 两套逐层 `rows` 相同的层表归纳，把 `StackShaped` 接到
`k+1`；`normalizeRuleListRows_structuralRuleTable_safeL_stackShaped` 直接
覆盖 Rust 形状规则表。`Safe` 仍不是 Rust `GaugeRule::check` 的逐位等价；
§6.5.27 的 `SafeChecked` 已把行列边界显式补上，但候选规则序列尚未整体切换。
这些定理仍只有 `[propext, Quot.sound]`，无 `Classical.choice`。
`WSPCanonicalNormalizeSearch` 把 §10.10 的 `layerBranches_min_eq` 接到真实
`normalize` 输出：`layerNormalizeTarget_shaped` / `layerNormalizeNext_shaped`
证单步归一化保 `LayerShaped`，`normalizeLayers_stateShaped` 归纳到整栈，
`normalizeLayers_stackShaped` 进一步保 `StackShaped`（递归右侧是
`target (next l L1)`，故拆 `shape_normalize_next` / `shape_normalize_target`，
并用 `shape_applyColNegs_left` / `shape_applyColSwaps_left` 处理 `next` 的列动作），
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
`normalizeLayers_length` 证层数不变，于是 `normalizeLayers_layerBranches_min_eq`
给出“归一化输出上过滤搜索最小键 = 全路径最小键”，
`normalizeNet_layerBranches_min_eq` 再经 `normalizeNet_layers` 落到
`(normalizeNet L).layers`。新增的 `zipper_stateLayerPaths_min_eq` /
`zipper_chooseFirstMin_stateLayerPaths_state_eq` 与路径投影均为
`[propext, Quot.sound]`；键表桥接、skeleton 最小键传递依赖
`Classical.choice`，属于证明级桥接。边界：`normalize` 前后搜索最小键相同已被
`normalizeNet_single_layer_searchMin_ne` 否定，也不是
“`canonicalize` 选中的网就是最小网”；`layerBranches` 的子状态现已丢掉已处理
当前层（`candidateNextLayer L1 l i :: post`），`layerBranches_child_length` 证
每步层数减一，因此 `n > 1` 的递归与 Rust `search(layer+1)` 对齐，不会再重复
处理已完成层。单层 kept 分支已由 `layerZipperKeptStep_eq_keptByMinKey` 逐分支
对齐；逐层 kept 递归与全候选 zipper 的 first-min 选中状态已由
`zipper_chooseFirstMin_stateLayerPaths_state_eq` 闭合；`normalize` 前后最小键相同
已被 `normalizeNet_single_layer_searchMin_ne` 否定，不再作为目标；选中 `Net` 的恢复已由
状态路径 / zipper 模型补上。
选中网自身的骨架键边界也已闭合：`candidateLayer_dims` /
`candidateNextLayer_dims` 与 `candidateLayer_uniform` /
`candidateNextLayer_uniform` 给单步维数/均匀 scale 不变，
`zipper_statePaths_dims` / `zipper_statePaths_uniform` 归纳到任意状态路径；
`netKey_lt_iff_skeleton_lt_of_dims_uniform` 证同维、同均匀 scale 下整网键序
等价于骨架键序，`zipper_statePaths_netKey_lt_iff_skeleton` 落到 zipper 任意两条
路径；`zipper_chooseFirstMin_skeleton_min_filtered` 用
`keyMin?_map_eq_of_orderIso` 把 first-min 选中网的整网键最小性搬到骨架键，
得到“选中网骨架键 = 过滤状态路径最小键”，
`normalizeNet_zipper_chooseFirstMin_skeleton_min` 再落到真实 `normalizeNet`
输出；`normalizeNet_zipper_chooseFirstMin_full_and_skeleton_min` 把整网键最小性
与骨架键最小性落在同一个 first-min 状态上，并保留整网长度等于归一化层数。
该段为存在性/覆盖性结论，允许依赖 `Classical.choice`。逐层递归的 `searchBest`
与键/状态正确性已由 `WSPCanonicalBestSearch` 补上：`searchBest_eq_foldBest_flat`
把递归搜索化成扁平状态路径表上的 `foldBest`，`searchBest_eq_foldBest_statePaths`
再把返回的具体状态固定为全状态路径摊平后的 first-min，`searchBest_mem_statePaths`
证该状态来自某条完整路径；`searchBest_state_eq_chooseFirstMin_statePaths` 把状态与
分层 `chooseFirstMinState?` 对齐，`searchBest_zipper_state_eq_stateLayerPaths` 接到
逐层 kept 过滤后的 zipper first-min，`searchBest_normalizeNet_state_eq_selected`
再把键与 `(pre, cur)` 状态一起落到真实 `normalizeNet` 输出。仍未闭合的是
`PrefixOf` 两条剪枝、`seen` 去重与 `stats` / 预算截断合成同一可执行递归。候选
两两不同性不是必要前提；Rust
`choices_at_min_layer_key` 的逐行过滤顺序与首行预筛下标已由
`WSPGaugeRowTable` 的 `rowAllowed_eq_table_lookup` / `rowKeys_getElem?` 对拍。
`WSPCanonicalStatePath` 先补通用状态路径层：`statePathsFrom` 与 `pathsFrom` 同构，
但叶子带回最终状态；`stateLayerPathsFrom` 只走 `minBranches`；
`statePathsFrom_keys` / `stateLayerPathsFrom_keys` 把状态路径投影回原键路径；
`chooseMinState?` 按 `concatKeys` 选最小状态（相等保留最后一个），
`chooseFirstMinState?` 则保留第一个，对应 Rust 的严格 `<`；
`chooseMinState?_key` / `chooseFirstMinState?_key` 证其整键等于 `keyMin?`，`_mem`
证状态来自原表，`chooseFirstMinState?_isSome` 给非空表的存在性；
`layerBranches_statePaths_min_eq` 把过滤状态路径的最小整键接到全状态路径。
边界：叶子状态仍是 `layerBranches` 的剩余后缀，完整网恢复由
`WSPCanonicalNetZipper` 补上。主定理公理面为 `[propext, Quot.sound]`，
`chooseMinState?_key` / `_mem` 只带 `[propext]`，均无 `Classical.choice`。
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
候选层两两不同不是必要前提：`netKey_inj_of_state_shaped` 已证形状合法层栈上
“整网键相等 ⇒ 状态相同”，对称候选即使产生相同层也不改变 first-min 选中的网。
仍未证 Rust `canonicalize` 的端到端 refinement；
`layerKey` 的 f32 尾部结构已由 `WSPGaugeFullKey` 抽成显式后缀，实际位模式转换
仍不在模型内。
`WSPCanonicalBestSearch` 把 Rust `search` 的 `best` / `best_key` 更新抽成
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
整键表的最小值。`mergeBest_assoc` / `foldBest_append` 给 incumbent 合并的结合律
与按分支表拆分，`foldBest_map_prefix` / `foldBest_filterMap_foldBest_map` 把同层
键前缀与“先分支内折叠、再整体折叠”对齐；`flatStatePathsFrom` 把路径键拼成扁平
`List Int`，`searchBest_eq_foldBest_flat` 证 `searchBest` 等于整张扁平路径表上的
`foldBest`，`flatStatePathsFrom_eq_map_concat` 再把扁平表与 `statePathsFrom` 逐项
`concatKeys` 对齐，`searchBest_eq_foldBest_statePaths` 因此把返回的具体状态固定为
全状态路径摊平后的 first-min，`searchBest_mem_statePaths` 证该状态来自某条完整
路径。`foldBest_state_eq_chooseFirstMin_statePaths` 把扁平 `foldBest` 与分层
`chooseFirstMinState?` 的状态选择对齐，`searchBest_state_eq_chooseFirstMin_statePaths`
给出 `searchBest` 的状态等于全状态路径 first-min；`searchBest_zipper_state_eq_stateLayerPaths`
再把该状态接到逐层 kept 过滤后的 zipper first-min，
`searchBest_normalizeNet_state_eq_selected` 最终把键与 `(pre, cur)` 状态一起落到真实
`normalizeNet` 输出。单层版本 `foldBest_key_eq_visit_ofKeys` /
`visit_ofKeys_eq_keyMin` 把 incumbent 折叠接到 `SearchTree.visit` 的层下界剪枝。
`WSPCanonicalPrunedSearch` 把 Rust 递归入口的前缀早退嵌回同一 DFS：
`searchBestPre` 显式携带已处理层键前缀 `pre`，叶子键为 `pre ++ finish s`；
`searchBestPre_eq_map_prefix` 证它等于 `searchBest` 结果统一前拼 `pre`，
`searchBestPre_nil` 把空前缀退化到 `searchBest`；
`foldl_mergeBest_eq_mergeBest_foldBest` 把左折 incumbent 折叠与整体 `foldBest`
对齐；`searchBestPruned` 带 incumbent、按 Rust DFS 顺序折叠，进入节点时若
`best < pre` 直接返回 `best`；`searchBestPruned_eq_mergeBest` 证任意 incumbent 下
剪枝结果等于 `mergeBest best (searchBestPre n pre s)`（剪枝分支用
`KeyLt.append_right` 说明子树全部叶子以 `pre` 为前缀），
`searchBestPruned_nil_eq_searchBest` 落到空 incumbent / 空前缀，与 `searchBest`
完全一致。`searchBestPrunedExact` 改用 Rust 原版同长前缀比较：
`prefixPruneExact pre best` 在 `pre.length ≤ best.length` 时就是
`keyLtBool (best.take pre.length) pre`；`keyLt_of_take_lt_of_length_le` 把“同长
前缀更小”桥到“完整键更小”，`searchBestPrunedExact_eq_mergeBest` /
`searchBestPrunedExact_nil_eq_searchBest` 证精确剪枝同样不改变键与状态。
`searchBestPrunedExactCount` 在同一 DFS 上旁路累加 `stats.pruned`，
`searchBestPrunedExactCount_fst_eq` 证计数不改变结果，
`searchBestPrunedExactCount_nil_fst_eq_searchBest` 落到 `searchBest`。
`SearchStats` / `searchBestStats` 把 `nodes` / `scanned` / `pruned` / `leaves` 与
`best` 放进同一个递归：进入节点计 `nodes + 1`，前缀早退只计 `pruned + 1`，非早退
节点把本层候选数计入 `scanned`，叶子计 `leaves + 1`；`searchBestStats_best_eq`
证 `best` 分量等于精确前缀剪枝结果，`searchBestStats_best_eq_searchBest` 落到
`searchBest`。`WithinBudget` / `searchBestBudgeted` 是结果级预算门：
`searchBestBudgeted_some_iff` 证成功返回的统计就是完整统计且落在预算内，
`none_iff` 证预算不足显式返回 `none`，`searchBestBudgeted_best_eq_searchBest` 证
成功时选中结果不变。`WSPCanonicalCostTree` 再把**未剪枝**候选 DFS 铺成
`BudgetPair.CostTree`：`searchCostTree` 的内部节点扫描代价是本层候选数，叶子是
完整键；`keys_searchCostTree` 证叶子键表等于全部扁平状态路径键统一前拼 `pre`；
`walk_searchCostTree_some_iff` / `none_iff` 把 `BudgetPair.walk` 的逐节点扣预算
契约落到这棵树上：成功 ⇔ 返回全部叶子键且节点、扫描预算都够，失败 ⇔ 至少一条
不足；`keyMin?_walk_searchCostTree_nil_some` 证预算成功时返回键表的最小键等于
`searchBest` 的键。`WSPCanonicalDedupSearch.searchBest_key_eq_dedupPaths_min` 把
`seen` 去重接到同一键结论：在 `key` 单射、分支键等长、可达不变量与存活前提下，
`searchBest` 的键等于 `dedupPathsFrom` 的最小键。证明串联三条已有结论：兄弟去重
不改变 `layerPathsFrom` 最小键、过滤搜索最小键等于全路径最小键、`searchBest` 键等于
全路径最小键。带状态版本 `dedupStatePathsFrom` 与 `dedupPathsFrom` 同一条遍历，
`dedupStatePathsFrom_keys` 证键投影，`dedupStatePathsFrom_subset_stateLayerPaths`
证仍是过滤状态路径，`keyMin?_dedupStatePaths_eq_stateLayerPaths` 证最小键不变，
`chooseFirstMinState?_dedupStatePaths_state_eq` 在 `fullKey` 对齐且单射时证
first-min 具体状态相同。另加 sibling-local 接口
`exists_dedupPath_value_eq_local` / `keyMin?_dedupPaths_eq_layerPaths_local` 及其
`_inv` 版本，把同余前提缩到同一节点的两个分支，避免要求 `netKey` 在不同
`pre / cur` 切分间全局单射。zipper 实例由 `zipper_sibling_fullKey_inj`（兄弟共享
`pre`，整网键相等 ⇒ 子状态相等）接上，
`chooseFirstMinState?_dedupStatePaths_zipper_state_eq` 证去重与过滤 first-min 状态
相同，`searchBest_state_eq_dedupStatePaths_zipper` 再把 `searchBest` 的具体状态接到
`seen` 去重后的 first-min 状态；`searchBest_dedup_normalizeNet_state_eq_selected`
进一步在栈形输入上把这条状态接到 `normalizeNet L` 的选中网。预算侧新增
`keys_keyCostTree_state`（`keyCostTree` 叶子键表与 `dedupStatePathsFrom` 拼接键表
逐项对齐）、`walk_keyCostTree_state` / `walk_keyCostTree_state_firstMin`（`walk`
成功键表的最小键落到 first-min 状态）、`walk_zipper_state_eq_searchBest`（该状态
等于 `searchBest` 选中状态）与 `normalizeNet_walk_state_eq_selected`（落到
`normalizeNet L` 选中网）。边界：保守版
`best < pre` 可能比 Rust 多剪；精确版在键长不短于前缀的形状不变量下与 Rust 的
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
模型边界：`searchBestFuel` 走未过滤/未去重的原始候选树，扫描扣费 `(step s).length`
与 Rust 非剪枝节点的 `layer_all` 一致；过滤/去重后的精确扫描成本与逐节点预算由
`keyCostTree` + `BudgetPair.walk` 建模。尚缺的是同时带 `all`（计扫描）与 `kept`
（递归子节点）的两列表递归，把 incumbent 剪枝与过滤/去重合成同一解释器。
`WSPCanonicalCostSearch` 已接入该递归：`searchBestCost all kept finish` 非剪枝节点
按 `(all s).length` 扣扫描、只折 `kept s`；`searchBestCost_some_stats` 证成功统计量
与 `searchBestStatsCost` 完全一致，失败侧已有节点耗尽、扫描耗尽与根预算为零三个
显式触发。`searchBestCost_some_used` 证剩余预算 = 初始预算 + 已消耗统计量，
`searchBestCost_mono` 证 cap 增大时结果不变，`searchBestCost_some_of_within` 证预算
覆盖统计量时必成功，`searchBestCost_some_le_caps` 证成功返回的剩余预算不超过 cap；
根调用 `searchBestBoundedCost_some_iff_within` / `searchBestBoundedCost_none_iff_not_within`
给出完整双向契约。`WSPCanonicalCostZipper` 再把两列表实例化到真实 zipper：
`zipperKept s = dedupBranches zipperFullKey (minBranches layerZipperStep s)`，
`all = layerZipperStep`；`statePathsFrom_zipperKept_eq_dedupStatePathsFrom` 证两条
状态路径表逐项相等，`searchBest_zipperKept_state_eq_searchBest` 与
`searchBestBoundedCost_zipper_some_state_eq_searchBest` 把预算返回的 `best` 具体
状态接到原始 `searchBest` 的选中状态；`searchBest_zipperKept_some_of_live` 从
`Live layerZipperStep` 补出去重树搜索成功，因此后一条不需要显式存在性前提。
`searchBestBoundedCost_normalizeNet_some_state_eq_selected` 再把预算成功返回的
具体状态落到 `normalizeNet L` 的 first-min 选中网。
`searchBest`、`searchBestPrunedExact`、`searchBestStats`、`searchBestBudgeted`、
`searchBestFuel_some_stats`、`searchBestFuel_some_used`、
`searchBestFuel_mono`、`searchBestBounded_mono`、
`searchBestFuel_some_of_within`、`searchBestBounded_some_of_within`、
`searchBestFuel_some_within`、`searchBestBounded_some_within`、
`searchBestBounded_some_iff_within`、`searchBestBounded_none_iff_within`、
`searchBestFuel_none_of_node_exhausted`、`searchBestFuel_succ_none_of_scan_exhausted`、
`searchCostTree`、`searchBest_key_eq_dedupPaths_min`、
`chooseFirstMinState?_dedupStatePaths_state_eq`、
`searchBest_state_eq_dedupStatePaths_zipper` 的主定理公理面为
`[propext, Quot.sound]`；
`searchBest_normalizeNet_key_eq_selected` / `searchBest_normalizeNet_state_eq_selected`
/ `searchBest_dedup_normalizeNet_state_eq_selected` 因引用规范化存在性结论带
`Classical.choice`。
`Nat.div_lt_of_lt_mul` / `List.nodup_range` 两条 core 引理带 `Classical.choice`，
已换成本地 choice-free 的 `div_lt_of_lt_mul` / `range_nodup`（另一个隐蔽来源是
`nil` 分支的 `simp at hlen`，改用 `Nat.noConfusion hlen`），可执行路径公理面仍为
`[propext, Quot.sound]`。Rust 锚点
`signed_permutation_enumeration_is_a_bijection` 在 `rows ≤ 6` 上把
“两两不同 + 总数 = `n! · 2^n` + 置换覆盖每个行号 + 与编号随机访问逐位一致”核过，
`signed_permutation_enumeration_is_a_bijection_at_production_sizes` 把双射扩到
7、8 行：利用枚举结构（置换字典序外层、符号掩码 `0..2^n` 内层）给每个
(置换编号, 掩码) 分配唯一槽位，用位图查重而不物化 10M 个候选，并抽样核对
`signed_permutation_at(index)` 落在编号 `index` 的槽位上，
`adjacent_swap_rules_realize_signed_permutation` 把规则序列与直接构造在
`[3,4,3,2]` 的 384 个候选上逐位核过；
`levelwise_argmin_not_beaten` 覆盖“逐层 min 的乘积”这一抽象形状；Rust `search` 的
兄弟去重也已建模（`dedupBySub` 按子树键保留首次出现，`mem_flatMap_dedupBySub` 给出
可达键集合相等，`dedupBySub_lower_bound` / `..._of_full` 给出下界不变——前提只有
“子树键是状态的函数”）；节点预算的行为契约也建模了：`WSPBudget.walk_contract`
证明“成功 ⇔ 燃料够，且返回值恰为全部叶子键”（`walk_keys` 成功⇒内容不变、
`walk_short_fails` 不足⇒报错、`walk_complete`/`walk_mono` 够⇒成功且结果不变）；
两条预算的联合契约由 `WSPBudgetPair` 覆盖：内部节点带本层候选数当扫描代价、叶子零
代价，`walk_bounds` 证成功自带“节点数与扫描量都不超”两条证书，
`walk_short_fails` 取逆否得“任一不足必报错”，`walk_complete` 证两够必成功，
`walk_contract` 给出
`walk nodes scans [t] = some ks ↔ ks = t.keys ∧ t.visitCount ≤ nodes ∧ t.scanWork ≤ scans`。
Rust 锚点 `bounded_success_returns_the_unbounded_result` 在四种形状 × 三个种子上
用无界搜索实测的 `nodes` / `scanned` 当预算，断言成功结果逐位相同、两条计数相同、
任一预算少一格必报错。仍未建模的是“具体 `Net` 的层候选数如何对应到节点代价”——
那是 Rust 的 `layer_choices` 构造，由该锚点测试盯着。

层内下界（`min_layer_key` + `layer_lower_bound > best_layer` 的 `stats.bounded`）也已
进 Lean：`IsLayerLowerBound S lb` 只要求没有候选键严格小于 `lb`；
`layer_lower_bound_excludes_candidate` 用 `KeyLt.trichotomy` 三分（更小违背下界、
相等退化成 `best < lb`、更大由 `KeyLt.trans` 串起来）证明 `KeyLt best lb` 时本层每个
候选都严格大于 `best`；`layer_lower_bound_excludes_full_key` 再拼上等长前缀与任意
后缀，说明整棵子树可以被剪掉；`exists_layer_lower_bound` 用 `exists_argmin` 说明
`min_layer_key` 枚举出的 argmin 满足这个前提。可执行锚点
`layer_lower_bound_is_the_true_minimum_and_prunes_nothing_smaller`：在 `[3,4,2]` /
`[3,5,2]` 各 4 个种子的每个隐藏层上独立重算候选层键，断言 `min_layer_key` 等于真实
最小值，并把末位减一得到严格更小的 `best`，断言每个候选层键都严格大于它。
公理面 `[propext, Quot.sound]`。

### 10.11 与 Rust `check` 对齐的加强版 Safe：`WSPGaugeRuleCheck`（2026-12-12）

原 `Safe` 只覆盖前向不变所需的行长条件；Rust `GaugeRule::check` 还会检查
`require_cols` 与 `Edit::SwapRows` 的行列边界。新增 `SafeChecked` 把差异显式
写成谓词：

- `swapAdjacent`：`2 ≤ L0.rows`、`2 ≤ L1.cols`；
- `swapAdjacentRow`：`row + 1 < L0.rows`、`row + 2 ≤ L1.cols`；
- `negateRow`：`row < L0.rows`、`row < L1.cols`；
- `setScale`：目标层存在、`row < L0.rows`、`0 < value`；
- `seq`：第二条在第一条执行后的网上检查；结构规则另要求 `StackShaped`。

`safeChecked_safe` 证 `SafeChecked → Safe`，`safeChecked_forward_eq` 直接复用
`GaugeRule.forward_eq` 得前向逐位不变。负结果也被机器复现：
`safe_swapAdjacent_1x1` 证 `Safe` 接受 `1×1` 上的 `SwapAdjacent`，
`not_safeChecked_swapAdjacent_1x1` 证 `SafeChecked` 拒绝；`SwapAdjacentRow`
有同样一对 `safe_swapAdjacentRow_1x1` / `not_safeChecked_swapAdjacentRow_1x1`。
Rust 锚点 `gauge_check_bounds::swap_adjacent_check_needs_two_rows_and_cols` 在
`[1,1,1]` 与 `[2,2,2]` 网络上核 `check` 的接受/拒绝。边界：未建模 `Patch`
事务执行、`bias_f32`、`resid` 与 f32 有限性；候选规则序列仍走原 `Safe`。
公理面 `[propext, Quot.sound]`，无 `Classical.choice`。

### 10.12 Rust 冒泡逐 pass 全域对拍：`rustBubbleKeys_eq_sortKeys`（2026-12-12）

§10.10 的有限证书只覆盖长度 ≤ 4 的小字母表。§10.12 把同一模块的证明推到任意
行键表：

- `rustScan`：内层循环从 `carry` 向右扫描，真分支输出较小者、把较大者继续
  向右带；`rustScan_map` 证它的键序列等于 `Bubble.passAux`；
- `rustPass_zero_eq_pass_of_nonempty` ★：任意非空 `order`，
  `rustPass keys order 0` 的键序列 = `Bubble.pass` 对该键序列的结果；
- `rustPass_append_suffix_pass` / `foldl_rustPass_append_shift`：已排好的后缀在
  后续 pass 中保持不动，剩余 pass 只缩短前缀；
- `rustBubbleFrom_map` ★：对任意初始 `order`，外层 `range order.length` 折叠的
  键序列 = `Bubble.sort` 对该键序列的排序；
- `rustBubbleKeys_eq_sortKeys` ★★：`rustBubbleKeys keys = sortKeys keys`，对任意
  长度与任意行键表成立；
- `rustPass_zero_eq_pass_of_nonempty_keyed`：把行号与行键配对后，单 pass 的配对
  序列 = `Bubble.pass` 在配对表上的结果，相等键保持原相对顺序；
- `rustBubbleFrom_keyed` / `rustBubbleOrder_keyed`：整个外层折叠携带
  `(行键, 行号)` 配对，结果 = `Bubble.sort` 对配对表的排序；
- `rustBubbleOrder_eq_bubbleOrder` ★★：对任意层 `l`，
  `rustBubbleOrder (rowKeys l) = bubbleOrder l`，最终 `order` 数组与 Lean 冒泡
  产生的行号排列逐项相等；
- `applySwaps_rustBubbleOrder`：`GaugeRuleAlg.permSwapsAux` 由该 `order` 生成的
  换位序列作用在 `range l.rows` 上，正好回到同一个 `order`。

实现细节：`rustPass` 的内层上界从 `keys.length - 1 - pass` 改写为
`order.length - 1 - pass`；循环每一步都保持 `order.length = keys.length`，所以
语义等价，但前缀归纳不必处理尾部越界空转。有限证书
`rustBubbleKeys_eq_sortKeysExec_small` 保留为独立的 `decide` 锚点。上述全域定理
公理面均为 `[propext, Quot.sound]`，无 `Classical.choice`。逐 step / pass 的键
序列、最终键表与最终 `order` 数组均已对齐；换位序列级相等已在 §10.13 证伪。

### 10.13 换位序列级对拍：负结果（2026-12-12）

`rustBubbleOrder_eq_bubbleOrder` 只对齐最终排列；两套实现实际执行的相邻换位
下标序列并不相同。把 Rust 的轨迹逐字记录为 `rustStepTrace` /
`rustPassTrace` / `rustBubbleTrace` / `rustBubbleSwaps`，并证明轨迹的 `fst`
确实是 `rustBubbleOrder`（`rustBubbleTrace_fst`）。然后：

- `rustBubbleSwaps_ne_permSwapsAux` ★（负结果）：在三行降序键表
  `[[1], [0], [-1]]` 上，
  - Rust：`[0, 1, 0]`；
  - `permSwapsAux`：`[1, 0, 1]`；
  - 两者最终 `order` 都是 `[2, 1, 0]`。

因此“逐项比较两套相邻换位的中间下标序列”不是待证缺口，而是**不成立**的命题；
共同可对拍的不变量是最终 `order` 排列。该负结果只依赖 `[propext]`，无
`Classical.choice`。

## 11. 状态爆炸预算

`--budget` 用编译器的 `parity` 程序扫 `max_len = 1..=6`：

```text
max_len words states_ref states_net same
1 3 3 3 true
2 7 5 5 true
3 15 7 7 true
4 31 9 9 true
5 63 11 11 true
6 127 13 13 true
7 255 15 15 true
8 511 17 17 true
9 1023 19 19 true
10 2047 21 21 true
11 4095 23 23 true
12 8191 25 25 true
13 16383 27 27 true
14 32767 29 29 true
```

两条读数（更正：这是前缀树构造读数，不是最小 DFA）：

1. **词表指数、前缀树状态线性**：前缀树节点数 = `2^(max_len+1) − 1`（指数），
   经 `from_accepts` + `DEAD` 全转移最小化后报 `2·max_len + 1`（线性，实测
   3 / 5 / 7 / 9 / 11 / 13）。
2. **线性来自域外转移 / `DEAD`，不是语言的真实结构**：parity 全域只有 2 个状态，
   声明域内也只需要 2 个；`2·max_len + 1` 是“把长度 3 之后的 `DEAD` 转移也拿去
   做 Moore 最小化”的产物。三状态 `at_least_two_ones` 见证同理。

含义：

- **计算成本**（穷举词表）随域指数增长，这才是 M0 只能到 6 位的原因；
- **读出的程序**（标准最小 DFA）不随域线性增长；`--budget` 报的是前缀树构造的
  相对状态数，不能当最小性上界；
- 域内状态数里有一半是「长度 / 域外转移」这个人为信息，不是语言的真实结构——
  这和 §8 的负结果同源。

这条预算也给出一个可操作的门槛：若要把域从 6 位推到 10 位，词表从 127 涨到 2047，
提取器本身仍然是线性的，成本全在穷举次数上。


## 12. M3：循环执行（真串行）

`compile_cell` 只编**一步**：输入 `[state(k), sym(3)]`，输出 `new_state(k)`；
`recurrent::run` 用同一个 cell 跑 `max_len` 步，状态由外部携带——同一组权重重复用。

测试 `cell_loop_matches_expanded`：对每个 ≤2 源的程序，循环结果与展开式前馈逐串等价，
且 `trace.len() == max_len`。当前 7 个 ≤2 源程序 × 15 个串全部通过。

三点差别：

| 项 | 展开（`compile`） | 循环（`compile_cell` + `recurrent`） |
|---|---|---|
| 层数 | `2·max_len + 2`（随步数增长） | 固定 2 层 |
| 权重复用 | 每步一组新权重 | **同一组权重重复调用** |
| 扇入 | 任意（常量单元补阈值） | 任意（常量放在 **AND 层输出尾部**，OR 层从中取） |
| 轨迹 | 需要单独抽取中间层 | `Run.trace` 天然是每步状态序列 |

「常量单元」放在**AND 层输出尾部**（`and_dim = 3k + c`），OR 层从那里取，所以循环版
现在也能吃任意扇入——`cell_loop_matches_expanded` 已覆盖 4 源与 9 源的程序（`benchmarks/wsp-internal-logic/src/compile.rs`）。
代价是 AND 层宽度多 `c` 列，但层数仍是固定的 2 层。



### 12.1 轨迹读数（`--trace-cell`，`max_len = 2`）

```text
parity "":   trace=[[1,-1], [1,-1]]   accept=true
parity "1":  trace=[[-1,1], [-1,1]]   accept=false
parity "11": trace=[[-1,1], [1,-1]]   accept=true
mod3  "11":  trace=[[-1,1,-1], [-1,-1,1]]  accept=false
paren "10":  trace=[[-1,1,-1], [1,-1,-1]]  accept=true
```

每个元素是一个 one-hot 状态向量，整条轨迹就是 DFA 的状态序列：

- `parity "11"`：初始 q0 → 读 1 翻到 q1（`[-1,1]`）→ 再读 1 翻回 q0（`[1,-1]`）→ 接受；
- `parity "1"`：读 1 翻到 q1 后，第二个符号是 `End` 自环，状态保持 → 拒绝。

这就是「读懂思考链」的直接形态：**每步状态可命名、可核对、可复算**，
不是从输出反推出来的叙事。

## 13. M2 为什么不做（网表级等价）

原计划接 `trit-circuit` 的 AIGER / SAT，评估后**明确不做**，三条理由：

1. **格式不匹配**：AIGER 是二值格式，三值网络要 2 位编码，门数翻倍。
2. **拒绝时序**：`trit-circuit` 的 AIGER 明确拒绝时序（`L > 0`），而 DFA 是时序对象；
   展开成组合电路后门数随 `max_len` 线性增长。
3. **没有增益**：M0 规模上穷举判据已经**完备**（`DIFF=0` 覆盖全部输入），
   SAT 只在「输入域大到不能穷举」时才有优势——那已经超出 M0 的声明域。

所以当前的等价判据保持 §6 的穷举逐串比对。这不是「暂时没排期」，是评估后认为不值得做。

## 14. 复算（含轨迹、干预、闭环、预算、循环）

```bash
cd benchmarks/wsp-internal-logic
cargo run --release -- --trace
cargo run --release -- --intervene
cargo test --release   # 含 compile_then_decompile（Tracr 闭环）
cargo run --release -- --budget   # 状态爆炸预算（max_len 1..=14）
```

## 15. 未证栏

- 核心 `at_least_two_ones` 只有**一个案例、一个域**（长度 ≤ 3）；另有 2-bit XOR
  第二夹具（`WSPLogicXor`）与 benchmark 的 `compile(parity,3)` / `compile(mod3,3)`
  （`WSPLogicCompile`）、`compile_cell` 的任意长度串行（`WSPLogicCell` /
  `WSPLogicCellWords`，含实际 `encode3` 串和 `WSPLogicCellAccept` 的任意步数
  接受；`WSPLogicCellAny` 单步任意 DFA + 条件版任意长度轨迹 + 二值输入接受桥；
  `WSPLogicCompileAny` 任意良构 DFA / 任意 `max_len` 的展开式 `compile` 整网
  L-C/L-D），但都仍是模型层/小规模语言；三位数十进制加法已在 §16 做最小实验，
  但仍只有 Rust 穷举、没有 Lean 锚点；3-bit 二进制加法器、括号匹配、Tomita #3 仍未做。
  M0f 另有 10 个程序（§10），但那是编译→提取闭环，不是本案例的泛化。
- 7 个前缀树状态里哪些是「语言状态」、哪些是「域截断造成的」，目前只靠人工对照；三状态
  DFA 已给出声明域内的正确程序，但“状态命名”仍没有通用判据。
- 轨迹层（§8）与穷尽干预（§9）都已做；Lean 的干预锚点覆盖 `at_least_two_ones`
  层 1 的 9 个单元、2-bit XOR 的 2 个单元，benchmark `compile(parity,3)` /
  `compile(mod3,3)` 最后一步 OR 层的 2/3 个状态位，以及 `compile_cell` 的
  任意长度串行轨迹（含实际 `encode3` 串）；但 cell ↔ 展开式只有 3/4 步固定桥，
  任意层/一般网络未证；**状态命名**仍是人工对照，没有程序化判据。
- Tracr 反向闭环**已做**：`compile_then_decompile` 覆盖 6 个程序，§10 扩到 10 个；
  但只在小 DFA/短域上，未测“恢复率 100%”的更大规模。
- 状态爆炸预算只到 `max_len=14`；更大域未测。
- 「最小 DFA 唯一」不等于「人类可读」：状态命名仍是人工步骤，没有判据。
- Rust `recurrent::run` 的初始状态是 `compile::initial_state(k)`（固定状态 0），
  Lean `runCellTrace` 也已固定从状态 0 起步，二者初始化一致。接受桥仍带
  `d.start = 0`，因为被比较的显式 `Dfa.run` 从 `d.start` 起步；benchmark 的
  `from_accepts` 与既有夹具都是 `start = 0`，任意 `start` 对原 `d.run` 的等式未证；
  起点归一化版把目标换成 `{ d with start := 0 }.run` 后覆盖任意良构 `d`。
- **展开式 `compile` 的通用性边界**：模型层已对任意良构 DFA / 任意 `max_len`
  证出 L-C/L-D（`WSPLogicCompileAny`），但还没有 Rust `compile.rs::compile`
  对任意 DFA 的权重级 refinement 定理。Rust 侧现有
  `scripts/wsp_compile_refine.py` 的逐实例差分（全部 1/2 状态 DFA ×
  `max_len 1..=3` + 固定种子 3..8 状态随机 DFA，550 个 DFA×`max_len`、
  703818 个整数逐位一致）；它是有限语料锚点，不是 universal refinement。
  固定 4 状态 DFA 的 176 个整数锚点与 `from_accepts` 抽样锚点仍在。
  负结果 `compile_ignores_suffix` 说明 `compile` 只读前 `max_len` 个符号；
  `compile_zero_init_cols` 说明 Rust 实现拒绝 `max_len=0` 的 0 列层。
- **读回方向**：`WSPLogicCompileExtract` 的 `readDfa_compile` / `extractDfa_compile`
  只证到归一化版本 `{ d with delta := normalizedDelta d }`，不是原 `d`；原因是
  `Dfa.WF` 允许 `delta` 缺项，缺失项在 `step` 里本来走自环。`readDfa_run_eq` /
  `extractDfa_run_eq` 只覆盖二值输入串。`k` 由调用方按 `d.accept.length` 传入，
  `maxLen=0` 无 OR 层不能读非自环转移；`extractDfa_*` 依赖 `Classical.choice`；
  也没有 Rust 权重级读回差分。任何“从任意 `Net` 自动 extract”都不成立。
- **edit DSL 的边界**：`WSPPatchDsl` 只证了逐点 `nop` / `write` / `diffTo` / `seq`
  的规则语义与事务桥；Rust `edit.rs` 的行级 / tile 级 / scale 编辑没有进逐点模型，
  逐点 DSL 也没有 Rust 解析或规则级差分锚点。`diffTo` 的精确到达需源/目标等长；
  `WSPPatchTx` / `WSPDiff` / `WSPPatchDsl` 的全部定理已 choice-free（`#print axioms`
  只出现 `[propext]` / `[propext, Quot.sound]` 或无公理，并由
  `scripts/lean_choice_free.py` 守门）。因此不能说“WSPPatchTx 的任意编辑都已有证明”。
- **结构级 gauge DSL 的边界**：`WSPGaugeDsl` 已覆盖第 `k` 层任意相邻
  `i`/`i+1` 单元换位、整行取反与 `setScale`（三值前向恒等），但不是任意 `i`/`j`
  对；`setScale` 的 Lean `Safe` 已要求 `0 < value`，Rust `Patch` 还额外拒绝
  非有限 f32；`WSPGaugeRuleCheck.SafeChecked` 已补上 Rust 的行列边界，但仍未
  建模 `Patch` 事务执行与 f32 有限性，不能称完整等价证明。Rust 解析器支持
  五种原子规则和二元 `seq (r1) (r2)`，但不是任意规则表达式；跨语言锚点是
  6 条 XOR 固定规则 + 18 条三层网扫描规则 + 1 条规范化序列 + 1 条
  `canonical-net`，共 26 条规则 / 594 个用例，另有 XOR / 三层网与 32 个随机
  小网的规范化测试，不是任意网络的 refinement。
- **规范化边界**：`gauge::normalize` 是快速启发式，只在 Rust 侧实现，Lean 只有
  固定三层网的 `normalizeRule` 锚点；精确的 `normalize(g(n)) = normalize(n)` 在
  重复隐藏行（seed 20）和全零隐藏行（seed 25）上失败。新增 `gauge::canonicalize`
  对隐藏层全轨道做有界枚举，按序列化键取最小元，固定三层网、16 个随机小网和
  seed 20 / 25 都通过精确不变性；单层候选数上限 `12_000_000`、搜索节点上限
  `500_000`、各层过滤累计扫描上限 `64_000_000`，超限报错；Lean 侧已证抽象搜索层的
  全局最小性（`ChoicesOf` / `LayerwiseArgmin` / `layerwise_argmin_is_global_min` /
  `exists_global_minimum`，公理面 `[propext, Quot.sound]`，无 `Classical.choice`），
  但没有 Rust `canonicalize` 的端到端 refinement 定理。逐层最小层键
  过滤之后，7 行单隐层的 `645_120` 个候选、7+3 / 7+6 / 7+7
  隐藏层（总候选乘积 `30_965_760` / `29_727_129_600` / `416_179_814_400`）都已
  在节点预算内完成，`expanded` 分别为 `7` / `13` / `9`。过滤靠“全局键以逐层键为
  前缀”排除候选，不改变最小元：这条论证现在有 Lean 侧的
  `CanonicalKey.KeyLt.append_of_length_eq` 与
  `CanonicalKey.layer_filter_excludes_candidate`（公理面 `[propext]`，无
  `Classical.choice`），层键等长前提也已由 `KeyLengthShape` 加四条 `*_keyShape`
  （换位 / 取反保行长之和与偏置长度）从模型内部给出、可经 `KeyLengthShape.trans`
  复合；`layer_choices` 的代价映射、`search` 的具体状态转移与预算截断仍未建模；
  置换这一半已由
  `WSPGaugePerm.perm_reachable_by_adjacent_swaps` 证（任意 `List.Perm` = 相邻换位
  复合），轨道规模由 `WSPGaugePerm.signedOrbit_len` 证成 `n! · 2^n`（`permsOf_len`
  / `allMasks_len` 分别数出 `n!` 与 `2^n`），成员关系双向（`mem_permsOf` /
  `mem_signedOrbit`：既不重讲真、也不遗漏，靠 `eraseFirst` 删首个元素的归纳），
  且 `permsOf_nodup` / `signedOrbit_exact` 证成两两不同（`inserts_nodup` +
  `eraseFirst_inserts` + `nodup_flatMap_of_disjoint`），`n! · 2^n` 是精确计数；
  编号与候选的对应函数已由 `WSPGaugeIndex` 覆盖（`unrank_perm` / `unrank_inj` /
  `permAt_mem_signedOrbit`），并已证到字典序：`permAt_lex_strict` 给严格递增，
  `permAt_surjective` / `permAt_enumerates_lex` 给覆盖，因此第 `r` 个恰好是字典序
  第 `r` 个；掩码侧 `allMasks_eq_map_maskBits` 对齐递归枚举，`maskBits_inj` /
  `maskBits_surjective` 给双射，`signedCandidate_bijective` 把
  `0..n!·2^n-1` 与 `signedOrbit (range n)` 完整对应；满射计数带
  `Classical.choice`，可执行路径不带；编号到真实 `Layer` 的变换由
  `WSPGaugeCandidate.signedLayer` / `candidateLayer` 接上，
  `candidateLayer_mem_layerCandidates` 证编号落在 `signedOrbit` 的物化像里，
  `layerCandidates_keyShape` 证任意候选层与本层层键等长（`KeyLengthShape`），
  Rust 锚点 `candidate_layer_gather_matches_production_transform` 与生产变换逐位
  对拍。
  7+6 / 7+7 只能用 gauge 不变性代替全枚举 oracle。
  候选已改为按编号游标惰性枚举（7 行层不再需要约
  `92 MB`），8 行单层 `10_321_920` 因此进入生产路径，release 约 `167..=328`
  毫秒（退化网约 `1.37` 秒，已实测并接受）；9 行单层仍被单层上限拒绝。输出层不排序，
  残差层直接拒绝。
- `cargo test` 当前全绿；本轮 `tests/gauge_rule.rs` 29 条，仍不构成对提取器
  在大规模上的正确性证明。




## 16. #11 隐性推理最小实验（三位数加法）

> 2026-12-18，Rust 穷举实验 + 模型级 Lean 锚点，入口 `benchmarks/wsp-internal-logic` 的 `cargo run --release -- --addition`。
> 本页声明域读数以 Rust 穷举为准；Lean 模型级锚点见 `lean/TritFormal/WSPLogicAddition.lean`，不逐位复刻 21,614 个权重，也没有“任意加法器都被隐式学会”的泛化结论。

网络 `addition::build()` 是手写三值前馈网：`[73, 75, 75, 66, 56, 28]`，21,614 个三值参数。
输入为 6 个十进制数字 × 9 位 unary 编码 + 19 个常量 `Pos`；显式按列执行“阈值 + 进位 +
合并输出”，其中 `c1/c2/c3` 分别是层 0/1/2 输出里的独立进位单元，且与用于计算当前位
数字的阈值 `q*_10` 分开（否则强制进位会顺带改掉已算好的低位输出）。

| 判据 | 声明域 | 读数 |
|---|---|---|
| L-C 输出等价 | `D_out`：全部 `1000 × 1000 = 1,000,000` 对三位数 | `checked=1000000 diff=0` |
| 隐藏进位可读 | `D_carry`：每位数字 ∈ `{0,4,5,9}` 的 `4^6 = 4096` 对 | `read_diff=0` |
| 隐藏进位可干预/承重 | `D_carry` × `c1/c2/c3` × 强制 `Neg/Pos`（`24,576` 次） | `intervention_diff=0` |
| 单点故障 + `repair` 行为恢复 | 故障：`q1_10` 的 `c1` 输入权重 `+1→0`；作用域=故障行；256 条样本 | `faulty_surface_diff=1024`（`D_carry`）；`edits=1 evaluated=58`；`restored_D_out_diff=0 restored_D_carry_diff=0` |
| 修复后的机制 | 同上，对修复后的网重跑 `D_carry` 读数/干预 | `carry_read_diff=0`，`intervention_diff=1024` |

**Lean 锚点（模型级）**：`lean/TritFormal/WSPLogicAddition.lean` 按 `addition.rs` 的行族方程建模：阈值行 `q m s = sign(2·(s−m)+1)`、门行 `AND-NOT` / `OR`、逐列进位链。证 `addition_net_eq_ref`（任意三位数输入上三列符号网络 = 显式逐列加法）、`addition_carries_eq_ref`（隐藏进位读数 = 参考进位）、`addition_forced_eq_ref`（`c1/c2/c3` 强制为 0/1 后尾部输出 = 强制后的参考输出）与负结果 `forced_carry_changes_output`（`0+4` 强制 `c1=1` 与 `c1=0` 输出不同）。边界：模型级行族/逐列语义，不是 75×75 稠密三值权重的逐位 refinement；权重实现与声明域读数仍由 `addition.rs` + Rust 穷举承担。

**关键负结果：行为修复不等于机制恢复。** `repair` 找到的单编辑补丁没有恢复 `c1` 权重，
而是把同层输入 `q0_10`（`c1` 的克隆副本，正常前向下与 `c1` 相等）的权重从 0 切成 `+1`，
从而在输入输出上等价地绕过被剪断的进位连线。修复后 I/O 在两个声明域上都全对、隐藏
进位单元的读数也仍全对，但强制 `c1` 时尾部网络不再跟随——只有 L-D 干预能检出这条
“检查通过但机制已被改道”的捷径。这也是 `repair` 作用域声明必须和结果一起报告的原因。

复算：

```bash
cd benchmarks/wsp-internal-logic
cargo run --release -- --addition
cargo test --release
```
