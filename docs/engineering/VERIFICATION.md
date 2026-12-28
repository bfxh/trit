# 形式化验证：主库三值语义（Verus）

> 状态：**M2 锚点**。K3 / Ł3 / B3 三值与 Belnap 四值的标量算子已有机器检查的
> 规格与证明；位平面/批量实现、并发与 `unsafe` 仍是缺口（见文末）。

## 1. 目标与边界

主库的三值语义是所有下游共享的稳定 API。测试只能抽样，Verus 用 SMT 对
**所有输入**检查规格。当前覆盖 `trit-core::value::Ternary` 的 K3、
`trit-core::algebra` 的 Ł3/B3，以及 `trit-belnap::B4` 的标量算子，
不改变运行时依赖、不改变 `cargo test --workspace` 的口径。

验证锚点是 `verus/`（独立 workspace，`publish = false`）：

```text
verus/
├── Cargo.toml        trit-verified：vstd + trit-core；独立 workspace
├── README.md         范围、运行方式、缺口
├── src/table.rs      K3 编码真值表（单一来源）
├── src/k3.rs         K3：Verus spec + 代数律 + exec
├── src/k3_impl.rs    主库 value.rs 的 K3 实现体（scripts/check_k3_impl.py 同步门）
├── src/l3.rs         Ł3：双倍刻度 spec + 代数律 + exec
├── src/b3.rs         B3：毒值吸收 spec + 代数律 + exec
├── src/b4.rs         Belnap 四值：双轨 bool spec + 代数律 + exec
├── src/bits.rs       位平面 TriBit 的 spec/exec（not/and/or）
├── src/lib.rs        模块出口
├── tests/bridge.rs   对拍 trit-core 的 K3
└── tests/bridge_algebra.rs  对拍 algebra 的 Ł3/B3 与 trit-belnap::B4
```

## 2. 信任链

```text
K3:  trit-core::value::Ternary        ≡  k3_impl.rs  （scripts/check_k3_impl.py，函数体逐字）
     k3_impl.rs                      ≡  spec        （src/k3.rs，Verus ensures）
Ł3:  trit-core::algebra::Lukasiewicz  ≡  l3.rs       （3×3）
B3:  trit-core::algebra::Bochvar      ≡  b3.rs       （3×3）
B4:  trit-belnap::B4                  ≡  b4.rs       （4×4）
BITS: trit-core::bits::TriBit          ≡  bits.rs     （spec/exec + Verus 逐位证明 + 8×8×64 对拍）
BULK: trit-core::bulk::TriVec          ≡  bulk.rs     （spec/exec + Verus 整向量证明 + tests/bridge_bulk.rs）
POINT: trit-core::bulk::TriVec 单点     ≡  point.rs    （get/set/from_ternary 视图等价 + tests/bridge_point.rs）
LEAN:  bulk.rs                          ≡  interop/lean/Trit/Bulk.lean（同一句话的模型层独立证明）
每行：执行版 ≡ spec（Verus ensures）
```

- `bridge.rs` 是穷举而非抽样：三值只有 3×3 组。
- `table.rs` 与 Verus 规格共用同一张表，避免“证明一份、运行另一份”。
- Verus 的 `exec` 版本（`knot_exec` 等）带 `ensures r == spec(...)`，
  证明可执行提炼与规格一致。

## 3. 运行

### 本地（WSL / Linux）

```bash
# 一次性：下载固定版本 Verus 0.2026.11.22.1ce6a59 + Z3 4.16.0（SHA-256 校验）
python scripts/verify.py --install

# 每次：检查工具链 → cargo-verus verify → bridge 对拍
python scripts/verify.py
python scripts/verify.py --report verify.json   # schema v1 报告（M4）
python scripts/verify.py --json                 # 同上，打到 stdout
python scripts/verify.py --only verify          # 只跑证明
python scripts/verify.py --engine verus         # 只跑 Verus
python scripts/verify.py --engine kani          # 只跑 Kani harness（Linux / macOS）
python scripts/verify.py --engine proptest      # 只跑三套代数的 proptest
python scripts/verify.py --engine all           # Verus + Kani + proptest
python scripts/verify_report_gate.py verify.json --strict  # 只读报告判红绿
```

Kani 需单独装（官方只发 Linux / macOS）：

```bash
cargo install --locked kani-verifier@0.69.0
cargo kani setup   # 下载 CBMC 6.11.0 + beta-2026-12-22（首个 Rust 1.102 beta），约 2 GB
```

依赖：

- `rustup toolchain 1.100.0-x86_64-unknown-linux-gnu`（`scripts/verify.py` 会检查）；
- `TRIT_VERUS_DIR` / `TRIT_Z3_DIR` / `TRIT_VERUS_TOOLCHAIN` 可覆盖默认路径。

Windows 原生 release 需要 MSVC linker（Visual Studio Build Tools）；
没有时在 WSL 里跑同一脚本。

### CI

`.github/workflows/verus.yml`：ubuntu-latest，装 1.100.0，下载固定版本
Verus（校验 SHA-256），跑 `scripts/verify.py --engine verus --report verus-report.json`
写 schema v1 报告，再由 `scripts/verify_report_gate.py --strict` 判红绿；报告作为
artifact 上传。门禁只读报告，不重跑引擎；`required` 项 skip 也算红（没跑不算绿）。

`.github/workflows/kani.yml`：ubuntu-latest 装 `kani-verifier 0.69.0` + `cargo kani setup`，
跑 `scripts/verify.py --engine kani --report kani-report.json`（逐条 harness），同一道
`verify_report_gate.py --strict` 判红绿。Windows / macOS 本机没有 Kani 时，`--engine kani`
会把 `kani.toolchain` 记成 `skip` 并给出理由，报告整体 `ok=false`（没跑不算绿）。
Kani job 在 M4.3 已尝试提升为 required，但 `python scripts/gitflow.py branch protect --apply`
拒推：当时 12 个开着的旧 PR（#1284–#1294、#1198）的 head 没有 `kani.yml`，设成必需会把
它们永久卡在「等一个不会上报的检查」。因此清单先维持 23 条；等这些 PR 清空或逐个
`gitflow pr sync` 带来 workflow 后，再加 `Kani proofs (trit-core)` 并 apply。

`.github/workflows/proptest.yml`：ubuntu-latest 跑
`scripts/verify.py --engine proptest --report proptest-report.json`，三条记录分别对应
`kleene` / `lukasiewicz` / `bochvar` 六个定律，再由同一道
`verify_report_gate.py --strict` 判红绿。proptest job 暂不进 required 清单；等 Kani
的旧 PR 队列问题解决后，再和它一起提。

### Creusot（只评估，不接）

M4.4 的结论是**不接必跑**：不加 `--engine creusot`、不加 CI job、不引入
`creusot-std` 依赖。理由与实测记录见
[CREUSOT.md](CREUSOT.md)：上游只覆盖 Linux / macOS；`./INSTALL` 需要 opam + Why3 +
四个求解器，本机冷启动约 35 分钟仍停在 opam 初始化；它要证的 `Ternary` 算子与
Verus / Kani / proptest 已覆盖的命题重叠。复评触发条件写在同文 §5。

## 4. 下游如何继承

- **代码**：下游依赖主库的 `trit-core`，拿到的是同一份实现（复核入口 `scripts/verify.py`）；
  验证锚点不进入运行时依赖。
- **复核**：下游在自己的 CI 里调用 `python /path/to/trit/scripts/verify.py`，
  或在 PR 模板中引用 `verus` workflow 的结论。
- **发布**：主库 tag 的 CI 必须包含 `verus` 与 `lean` job（复用同一套证明工作流，未过不发）；下游锁主库版本即锁验证结论。（门禁：`scripts/ci_integrity.py`）

“所有依赖主库的都依赖它”在这里的含义是：**验证只做一次，结论随主库版本传播**，
而不是每个下游各复制一份三值逻辑再各自证明。

### 4.2 单点操作（`get` / `set` / `from_ternary`）

`verus/src/point.rs` 新增三条 exec 与配套 spec（位级 lemma 在 `point/proofs.rs`）：

| exec | 语义口径 | 证明位置 |
|------|----------|----------|
| `get_at(len, ones, unknowns, i)` | 第 `i` 位 == `tri_at(ones@, unknowns_view, i)` | `point.rs`（`bit_at_extract` 对齐 `(w >> b) & 1`） |
| `set_planes(len, ones, unknowns, i, v)` | 结果视图 == `set_at_spec`：第 `i` 位换成 `v`、其余不变 | `point/proofs.rs::set_view_equiv` |
| `from_ternary_planes(values)` | 结果视图 == `values@` | `point/from_ternary.rs`：逐点调用 `set_planes` + `prefix` 循环不变式 |
| （结构不变式） | `wf` 保持：两个平面在 `len` 位内互斥 | `point/wf_lemmas.rs::set_word_wf` + `wf_none` |

关键设计：把「第 `i` 位的掩码」显式写成参数
`mask_word(w, word, bit) = if w == word { bit } else { 0u64 }`，
位级推理只落在 `u64` 上（`int` 位移不进 bit-vector 求解）；
`mask_bit_at` 证 `bit_at(mask_word(...), b) == (w == word && bit_at(bit, b))`，
`bit_self` 证 `bit == 1 << s` 时 `bit_at(bit, b) == (b == s)`。

结构不变式：`wf`（两平面互斥）已随单点写一起证——`set_word_wf`（单字写互斥）与
`wf_none`（全零平面 + `None`）支撑 `set_planes` / `from_ternary_planes` 的
`wf` ensures；`from_ternary` 的 exec 用逐点调用
`set_planes` 代替主库的惰性 `get_or_insert_with`（语义一致，验证工作区不追性能）；
单点操作不改变 `len` 之外的位（输入 padded ⇒ 输出 padded），`tests/bridge_point.rs` 对拍主库覆盖。
单点操作同时补了运行时对拍：`get`/`try_get` 逐位与标量一致、越界报错；
`try_set` 后逐位一致且清空最后一个 `Unknown` 时 `unknowns()` 归一为 `None`。

## 4.1 Lean 锚点（`interop/lean`，模型层）

`interop/lean` 是一个固定 Lean 4.37.1、零 Mathlib 的独立 Lake 包。它不从
`trit-core` 取代码，而是用符号模型证明同一批命题；与 Verus 的分工是
“模型层 / 代码层”，细节见 [`LEAN.md`](LEAN.md)。

- `Trit/Bulk.lean`（本轮新增，35 条定理）：`fromTernary`/`get`/`set` 的
  视图律与 `wf` 维持；`andv`/`orv`/`notv`/`andvB3`/`orvB3` 的视图逐位等于
  标量运算。位平面公式与 `bulk.rs` 的 `o_out/f_out/x_out` 逐字同形。
- 证明对 `∀ len`、`∀ i` 成立，不是抽样；`lake build` 7 个目标，无 `sorry`。
- 数据桥 `lake exe tritLean → interop/runner --bridge` 目前覆盖
  K3/B4/Pack5 共 738 条；`TriVec` 的 bulk profile 是下一轮（`LEAN.md` §7）。

**为什么小仓库能直证**：三值语义的模型是符号的（3 元素代数 + 位公式），
一条 `∀ i < len` 的定理覆盖任意长度；需要 64 位字打包、`Vec` 分配、
padding 掩码的部分才落到代码级，那由 Verus 与 bridge 对拍承担。

## 4.1.1 Rattle 启发加固：规格隔离、端到端 refinement 与 WSP 类型状态

- **规格隔离**：新增纯定义规格目录 `lean/TritFormal/Spec/`，首批登记 `BulkSpec.lean`（`andScalar` / `Canonical` / `AndRefines`），引擎语义安全包新增的规格见 §4.1.2，全部由 `.github/lean-spec-files.txt` 锁定；`scripts/lean_proof_triple.py` 从结构上禁止规格文件出现 `theorem` / `lemma` / `by` / `sorry` / `axiom` / `partial` / `unsafe` 等证明或逃逸构件，并要求每个规格被非伞证明模块 import、至少被一条 `expect=reject` 变异覆盖。
- **规格反向变异门**：`scripts/lean_spec_mutants.json` 登记 `bulk-spec-bochvar-to-k3`、`bulk-spec-kleene-to-b3`、`bulk-proof-wrong-alg` 三条变异；`python3 scripts/lean_proof_triple.py --spec-mutation` 编译控制组与每个变异体，控制组必须过、变异体必须被拒。
- **证明卫生棘轮**：`scripts/lean_axioms.py` 新增 `unsafe` 零容忍与 `partial` 逐文件基线（`scripts/lean_partial_baseline.json`，现有 14 处只降不升）；`native_decide` 基线同步收紧。`scripts/lean_choice_free.py` 改为按目标文件配置公理白名单：既有 WSP 证明仍只许 `{propext, Quot.sound}`，`BulkRefines` 因复用既有 `BitVec.getLsbD` 定义允许 `{propext, Quot.sound, Classical.choice}`，任何自定义公理仍判红。
- **端到端 refinement**：`lean/TritFormal/BulkRefines.lean` 证明 `trit-core::TriVec::and_assign` 的堆布局（`HeapVec` / `toPacked` / `andAssign`）细化到标量语义 `BulkSpec.andScalar`（纯二值 / K3 / Ł3 / B3），主定理 `BulkRefines.andAssign_refines`；同文件保留反例锚点 `andScalar_k3_ne_b3` 与正例锚点 `andScalar_eq_k3_of_binary`，由证明三件套门禁检查。
- **WSP 类型状态**：`trit-wspace` 新增四组类型状态入口，将重复运行时检查前移到一次性状态迁移：
  - `Patch::checked` → `CheckedPatch`：按架构做一次整体校验，同架构网络复用；`apply` 只做一次 O(层数) 架构比对，不再逐条 `validate_one`。
  - `Patch::apply_bound` / `Journal::bind` → `BoundJournal<'a>`：独占借用 `&mut Net` 期间网络不可能被别的补丁修改，`undo` 直接逆序写回，跳过架构与校验和复查；`Journal::try_undo` 仍保留原语义。
  - `AuditLog::verify` → `VerifiedAuditLog<'a>`：验链一次后可在同一视图上重复 `replay_net` / `replay`，不再每次重算整条哈希链。
  - `ShardCursor::validate` → `ValidatedShardCursor`，以及 `ShardReplay::try_resume` / `ShardReplay::resume`：恢复检查点或游标时一次性校验 oracle 表与计数，非法检查点立即报错；合法路径后续 `push` 不再每次做 O(oracle 表) 扫描。
- 回归入口：`cargo test -p trit-wspace --test typestate`（4 条集成测试）覆盖复用校验、借用绑定撤销、已验链重放、合法/非法检查点与游标状态不变性。

### 4.1.2 引擎语义安全包：从单点证明到面上保证

把 Rattle 式“纯规格 + refinement + 反向变异 + 公理审计”从 `TriVec::and_assign`
推广到引擎热路径：

| 覆盖项 | 规格 / 证明 | refinement 主定理 | 关键点 |
|---|---|---|---|
| `TriVec::or_assign` | `Spec/BulkOrSpec.lean` / `BulkOrRefines.lean` | `orAssign_refines` | K3/Ł3 格序或、B3 毒值或、纯二值捷径全覆盖；反例 `orScalar_k3_ne_b3` |
| `TriVec::not` | `Spec/BulkNotSpec.lean` / `BulkNotRefines.lean` | `not_refines` | 字级取反逐位等于 `Ternary.knot`，输出保持 `HeapVec` / `Packed` 良构；正例对合、反例区分真假 |
| `TriVec::{to_bools, count_unknowns, PartialEq}` | `Spec/BulkQuerySpec.lean` / `BulkQueryRefines.lean` | `query_refines` | 规范化前提下查询/相等接口的端到端契约：`to_bools` 返回 `some` 当且仅当有效位全为二值且长度/逐位取值正确；`count_unknowns` 等于有效位未知数；`PartialEq` 按三值语义相等，与 `unknowns = none` / 全零 `some` 的表示差异无关；正例 `query_positive_example`、反例 `query_negative_unknown_ne_false` |
| `TriVec::{try_from_binary, from_bools, from_ternary, try_get, try_set, try_word}` | `Spec/BulkApiSpec.lean` / `BulkApiRefines.lean` | `bulkApi_refines` | 构造/单点/错误语义收束：`try_from_binary` 的字数不足精确返回 `PlaneTooSmall`，成功时长度、逐位值与尾部清零正确；`from_bools` / `from_ternary` 保留逐位值，三值构造仅在无 `Unknown` 时二值并可往返解包；`try_get` / `try_set` / `try_word` 的越界错误分支、写后读/frame 与 lane 读出全部对齐模型；正例 `bulkApi_positive`、反例 `bulkApi_negative` |
| `trit-eval::eval_bitwise` | `Spec/EvalSpec.lean` / `EvalRefines.lean` | `evalBit_refines` | 逐 lane `TriBit` 与/或/强加/蕴含/等价全部对齐 `IrCert.evalOp`；任意表达式树、任意赋值、三套代数；反例 `evalOp_k3_ne_l3_xor` |
| `trit-eval::eval / eval_within` + `Assignment` | `Spec/EvalEntrySpec.lean` / `EvalEntryRefines.lean` | `evalEntry_refines` | 命名赋值环境与命名表达式求值镜像 Rust 标量入口：`Assignment::set/get` 满足同键覆盖、异键 frame；`eval_within` 在预算通过时返回 `eval` 值、拒绝时返回错误；`evalNamed_toIndexed` 证明翻译成功时与既有 `EvalSpec.evalScalar` 同值，把标量入口接到 `eval_bitwise` 的 refinement 链上；反例 `evalEntry_negative` |
| `trit-ir::passes::Pipeline::{run, run_verified}` | `Spec/PipelineSpec.lean` / `PipelineRefines.lean` | `foldSimplifyPipeline_refines` | 编排层契约：泛型 `pipeline_refines` 证明任意局部 sound 的 pass 列表保持语义且报告条数/名字顺序一致，`pipeline_reports_bounded` 在局部不增节点数时给出每条报告界；具体 `foldPass` / `simplifyPass` 实例化并串联；`run_verified` 成功路径与 `run` 共用节点表编排模型，复核器由 Kani/差分测试覆盖；正例 `pipeline_positive`、反例 `pipeline_negative` |
| `trit-eval::{truth_table, truth_table_within, equivalent, equivalent_within}` + `Assignment` 编号编解码 | `Spec/EvalEnumSpec.lean` / `EvalEnumRefines.lean` | `evalEnum_refines` | 真值表与等价穷举模型：`truth_table_within` 按首次出现变量表生成 `3^n` 行并校验深度/节点/变量/行预算；`equivalent_within` 在两侧变量并集上扫描首个反例，给出 `IsFirstMismatch` 与解码反例环境；`Assignment` 的 `try_assignment_index` / `assignment_index` 在 `3^n ≤ u64` 域内实现三进制编号，`try_decode_assignment` / `decode_assignment` 去重并拒绝越界；正例 `evalEnum_positive`、反例 `evalEnum_negative` |
| `trit-ir::enumerate::{truth_table, equivalent}` | `Spec/EnumerateSpec.lean` / `EnumerateRefines.lean` | `irEnumerate_refines` | 枚举复核层契约：按枚举器数字约定 `0=False / 1=Unknown / 2=True` 生成 `3^n` 行真值表；变量数超过 `MAX_ENUM_VARS = 8` 返回精确 `TooManyVars { vars, limit }`；`equivalent` 在预算内返回第一条反例（含赋值与两侧结果）当且仅当不全等；正例 `irEnumerate_positive`、反例 `irEnumerate_negative` |
| `trit-ir` 常量折叠 | `Spec/IrPassSpec.lean` / `IrPassRefines.lean` | `fold_refines` | 折叠保语义且表达式树不增；反例 `evalOp_k3_ne_b3_and` 证明代数分派不能省 |
| `trit-ir` CSE | 同上 | `cse_refines` | CSE 根读数等于原表达式，节点表长度 ≤ 原树大小 |
| `trit-eval::simplify` | `Spec/SimplifySpec.lean` / `SimplifyRefines.lean` | `simplifyWith_refines` | 递归结构重写（双否定 / 常量折叠 / 单位元 / 幂等 / 吸收 / 毒值 / 交换规范化 / Kleene 蕴含展开）+ 语义常量检测；语义不变、默认选项下树不增；反例 `bochvar_no_absorption` |
| `trit-ir::passes::Simplify` | 同上 | `irSimplify_refines` | Rust pass 委托 `trit-eval::simplify_with`（默认选项），继承同一 refinement；节点表重建语义由 `compile_correct` 承接 |
| `trit-ir::Ir::from_expr` | `Spec/IrEvalSpec.lean` / `IrEvalRefines.lean` | `irCompile_refines` | 编译节点表的根下标落在表内、节点数等于表达式树大小；模型对应 `Ir::from_expr` 的 arena 构建 |
| `trit-ir::Ir::eval` | 同上 | `irEval_refines` | 把 `IrSemantics` 的 `compile_correct` 收束到隔离契约：先编译再按绝对下标线性求值，根值等于原表达式求值；反例 `irEval_negative` |
| `trit-ops::pack::pack_row` | `Spec/PackRowSpec.lean` / `PackRowRefines.lean` | `packRow_refines` | 64 位双导轨逐位 refinement：按 trit 下标把 `+1` / `-1` 写入 `pos` / `neg` 对应字位、不产生额外位，且超出 `bpr` 个字的字保持清零；正例 `packRow_neg_only_pos_zero`、反例 `packRow_pos_ne_neg` |
| `trit-ops::simd::MASK_LUT` | `Spec/MaskLutSpec.lean` / `MaskLutRefines.lean` | `maskLut_refines` | 256×8 字节掩码查表构造 refinement：行 `b < 256`、lane `k < 8` 时等于 `(b >> k) & 1` 命中的 `-1` / `0`，表外为零；正例 `maskLut_low_bit_is_neg`、反例 `maskLut_bit_order_matters` |
| `trit-ops::pack::Rail::from_planes` | `Spec/RailSpec.lean` / `RailRefines.lean` | `fromPlanes_refines` | 双导轨长度与分配字数一致、逐字 `pos &&& neg = 0`、尾字 `len % 64` 以上清零三段校验的 soundness+completeness：`from_planes` 返回 `some` 当且仅当满足 `RailFromPlanesRefines`；正例 `fromPlanes_accepts_clean`、反例 `fromPlanes_rejects_overlap` |
| `trit-ops::pack::Trytes` | `Spec/TrytesSpec.lean` / `TrytesRefines.lean` | `trytes_refines` | 每字节 5 trit 基 3 编解码（低位在前 `Σ(t_i+1)·3^i`）：`from_trits` 字节数 `ceil(len/5)`、每字节 `<243`、合法 trits 往返；`from_codes` 接受当且仅当长度正确且每字节 `<243`；正例 `trytes_code_is_base3`、反例 `trytes_rejects_out_of_range_code` |
| `trit-core::pack` 5-trit/byte 线格式 | `Spec/CorePackSpec.lean` / `CorePackRefines.lean` | `corePack_refines` | `pack` / `pack_into` 线格式与长度、`unpack` / `unpack_into` 容量检查和首非法字节拒绝、`unpack_canonical` 精确字节数与尾部 padding 校验、`Packed5` / `Packed5Vec` 合法字节边界与索引取值；正例 `corePack_positive`、反例 `corePack_negative` |
| `trit-core::f3` 双位平面 GF(3) `sum_mod3` / `dot_mod3` | `Spec/F3Mod3Spec.lean` / `F3Mod3Refines.lean` | `f3Mod3_refines` | 把 `ones` / `unknowns` 双位平面建模为 `List Word64`：`sum_mod3` 的 `(popcount(ones) + 2 * popcount(unknowns)) % 3` 等于逐字逐 bit 的 GF(3) 数字和；`dot_mod3` 的 `same` / `diff` 乘积平面 popcount 合成等于逐 bit `digit(x) * digit(w)` 标量点积，等长 `ones` 字序列承接 Rust `assert_eq!(len)` 前置；正例 `f3Mod3_positive`、反例 `f3Mod3_negative` |
| `trit-core::limits` 表达式预算与枚举上限 | `Spec/LimitsSpec.lean` / `LimitsRefines.lean` | `limits_refines` | 把 `check_expr` 的显式栈遍历建模为 0-based 深度偏移 + 节点计数 + 粘性错误状态：成功当且仅当深度与节点数都在 `Limits` 内，深度/节点错误只在实际超限时出现，预算不足必返回错误；`checked_pow3` 证明 `3^n ≤ u64::MAX ↔ n ≤ 40` 并给出溢出分支，`check_vars` 按 `variablesOf` 去重长度判定变量预算，`Limits::default` 钉住 256 / 100000 / 12 / 1000000；正例 `limits_positive`、反例 `limits_negative` |
| `trit-core::tristate` 三态总线与多驱动解析 | `Spec/TriStateSpec.lean` / `TriStateRefines.lean` | `tristate_refines` | 把 `resolve` / `resolve_all` / 字符与三值转换 / `TriStateDriver::output` / `resolve_drivers` / `TriStateBus::resolve` 建模为纯状态机：`HighZ` 是单位元、相反电平精确报告左右顺序、多驱动按非高阻数量 ≥2 判冲突（同值双驱动也算）并按 lane 升序收集、总线先检宽度再逐 lane 首冲突；正例 `tristate_positive`、反例 `tristate_negative` |
| `trit-ops::pack::Rail::from_trits / to_trits` | `Spec/RailBitsSpec.lean` / `RailBitsRefines.lean` | `railBits_refines` | 把双导轨编解码建模为 `fromTritsPos` / `fromTritsNeg` 与逐位 `readAt`：`from_trits` 字数等于 `allocWords`、每个 trit 按 `+1` / `-1` 落位、合法 trits 经 `from_trits` 后由 `to_trits` 原样还原；正例 `railBits_roundtrip_example`、反例 `toTrits_pos_ne_neg` |
| `trit-ops::pack::Rail::dot / dot_scalar` | `Spec/RailDotSpec.lean` / `RailDotRefines.lean` | `railDot_refines` | 字级 `AND + popcount` 点积模型与逐 trit 标量点积模型一致：对任意合法双导轨，`dotWords = dotScalar`；包含空导轨 `len = 0` 尾位干净修复后的统一模型；正例 `railDot_positive_example`、反例 `railDot_pos_ne_neg` |
| `trit-ir::skeleton::skeleton` | `Spec/SkeletonSpec.lean` / `SkeletonRefines.lean` | `skeleton_refines` | 节点表首行 `nodes <count>`、`var`/`const`/`not` 取第 3 token、其余算子取第 4 token 与行输出拼接模型；正例 `skeleton_positive`、反例 `skeleton_negative`；`skeleton_anchor.rs` 对拍真实节点表规范化与词法边界 |
| `trit-ops::shape` | `Spec/ShapeSpec.lean` / `ShapeRefines.lean` | `shape_refines` | `gemv_f32` / `gemv_q4` 形状守卫（维数上限、乘积上限、32 对齐与权重长度）、`arg_usize`/`arg_pair` 首现语义与 `check_bench_args` 模型；正例 `shape_positive`、反例 `shape_negative`；`lean_shape_anchor.rs` 对拍真实守卫 panic 与参数解析 |
| `trit-ops::quant` | `Spec/QuantSpec.lean` / `QuantRefines.lean` | `quant_refines` | `quantize_with_report` 的残差平方和、原值平方和、零计数与 `rel_err^2`/零占比模型，含空输入与零范数回退；正例 `quant_positive`、反例 `quant_negative`；`lean_quant_anchor.rs` 对拍真实报告 |
| `trit-ops::pool` | `Spec/PoolSpec.lean` / `PoolRefines.lean` | `pool_run_refines` | `Pool::new` 线程钳制与 `Pool::run` 顶层状态机（单线程直调、派发 0..n-1、嵌套/残留 job/主线程/worker panic 优先级与状态复位）；正例 `pool_positive`、反例 `pool_negative`；`lean_pool_anchor.rs` 对拍真实派发与 panic 传播 |
| `trit-ops::trit` | `Spec/TritSpec.lean` / `TritRefines.lean` | `trit_refines` | 平衡三值 `Tri` 构造校验、夹取、取反、乘法、饱和加、Kleene/Łukasiewicz 运算、`sign_of` 符号分类与 `Ternary` 双射；合同拆为 `TritCoreRefines` + `TritOrderRefines`；正例 `trit_positive`、反例 `trit_negative`；`lean_trit_anchor.rs` 对拍真值表与边界 |
| `trit-ops::quant::{check, scale}` | `Spec/QuantScaleSpec.lean` / `QuantScaleRefines.lean` | `quant_scale_checked_refines` | `inverse_scale` 的 f32 位模式有限/正性判定与“非法 scale 优先、首非有限下标”错误优先级，`scale_for` 三条非零回退（空输入 `1.0`、其余 `1e-8`），`quantize` 正 scale 符号/长度保持；正例 `quant_scale_positive`、反例 `quant_scale_negative`；`lean_quant_scale_anchor.rs` 对拍真实返回与数值 |
| `trit-ops::simd::{act, scalar}` | `Spec/SimdScalarSpec.lean` / `SimdScalarRefines.lean` | `simd_scalar_checked_refines` | `act::check` 的 32 对齐优先与首非有限、`quantize_act_q8` 输出长度/块数覆盖；f16 位域分类、64-bit 双导轨掩码点积与 `row_dot_mask2`、f32/f16 zip 点积、Q4_0 nibble 偏移与块级乘积；合同拆为 `F16Refines` / `MaskDotRefines` / `Q4Refines`；正例 `simd_scalar_positive`、反例 `simd_scalar_negative`；`lean_simd_scalar_anchor.rs` 对拍真实内核 |
| `trit-ops::bench` | `Spec/BenchSpec.lean` / `BenchRefines.lean` | `bench_refines` | `to_f16` 位域截断与边界、Q4_0 nibble 打包/块长度、`ternary_weights` 的 xorshift64 确定性、7 内核轮转 `[0, 3, 6, 2, 5, 1, 4]`；正例 `bench_positive`、反例 `bench_negative`；`lean_bench_anchor.rs` 对拍真实位转换、块打包、权重与 `measure_rounds` |
| `trit-ops::interval` | `Spec/IntervalSpec.lean` / `IntervalRefines.lean` | `interval_refines` | `Interval::new` 倒序/缺失端点 Empty 化、四则与 sqrt 的 Empty 吸收/除零/负定义域拒绝、`finish` 先加宽 1 再溢出闸、点包含/子集、`widen_down`/`widen_up` 的 ±0/±1/±Inf/NaN 位模式；合同拆为 `IntervalCoreSpec` / `IntervalGuardSpec` / `IntervalSetSpec` / `WidenBitsSpec`；正例 `interval_positive`、反例 `interval_negative`；`lean_interval_anchor.rs` 对拍构造、运算与加宽位模式 |
| `trit-ops::gemv` | `Spec/GemvSpec.lean` / `GemvRefines.lean` | `gemv_refines` | 阈值常量、`autoKernel` 行数/线程条件与 rail/tryte 合法内核分派、每行 64-bit/5-trit 存储尺寸与表项数、`encodeChunk` 三进制小端编码小于 `3^len`、`splitMap` 低/高字节与 `% 9`/`/ 9` 拆表查表等价；合同拆为 `GemvConstantsSpec` / `GemvDispatchSpec` / `GemvPackingSpec` / `GemvSplitSpec`；正例 `gemv_positive`、反例 `gemv_negative`；`lean_gemv_anchor.rs` 对拍真实常量、形状、分派 panic 与拆表逐位一致 |
| `trit-sat::encoder` | `Spec/EncoderSpec.lean` / `EncoderRefines.lean` | `encoder_refines` | dual-rail 互斥与三值语义、二值快速路径 AND/OR/IMPLIES/EQUIV/STRONG_ADD、任意一元/二元真值表逐行精确性、`assert_unequal`/`assert_equal`、初始状态/计数与 8 个 `encoding_size` 规模锚点；合同拆为 `GateSpec` / `CountSpec`；正例 `encoder_positive`、反例 `encoder_negative`；`lean_encoder_anchor.rs` 对拍真实编码规模与门/真值表语义 |
| `trit-sat::symbolic` | `Spec/SymbolicSpec.lean` / `SymbolicRefines.lean` | `symbolic_refines` | dual-rail 模型解码、`satisfiable` / `premise_counterexample` 追加约束、`assumptions` 假设文字固定、`MonotoneDown` 下的对偶最小化循环（结果仍不可满足且保留变量逐位必要）与 `symbolicResult` 标记；合同拆为 `DecodeSpec` / `ClauseSpec` / `AssumptionSpec` / `MinimizeSpec`；正例 `symbolic_positive`、反例 `symbolic_negative`；`lean_symbolic_anchor.rs` 对拍真实等价判定、最小反例充分性/极小性、satisfiable 与 premise 反例 |

- **纯规格隔离**：现有 44 个 Spec 文件（`BulkSpec` / `BulkOrSpec` / `BulkNotSpec` / `BulkQuerySpec` / `BulkApiSpec` / `EvalSpec` / `EvalEntrySpec` / `EvalEnumSpec` / `EnumerateSpec` / `IrPassSpec` / `SimplifySpec` / `IrEvalSpec` / `PipelineSpec` / `PackRowSpec` / `MaskLutSpec` / `RailSpec` / `TrytesSpec` / `RailBitsSpec` / `RailDotSpec` / `CorePackSpec` / `F3Mod3Spec` / `LimitsSpec` / `TriStateSpec` / `SkeletonSpec` / `ShapeSpec` / `QuantSpec` / `PoolSpec` / `PoolInternalsSpec` / `BlockCodesSpec` / `TritSpec` / `QuantScaleSpec` / `SimdScalarSpec` / `BenchSpec` / `IntervalSpec` / `GemvSpec` / `EncoderSpec` / `SymbolicSpec` / `FrameSpec` / `AssignmentMetaSpec` / `SimplifyDerivedSpec` / `IrRoundtripSpec` / `CheckerAnchorSpec` / `EmitSpec` / `SpecCheckerSpec`），只含 `def` / `structure` / `inductive`；`.github/lean-spec-files.txt` 现有 44 个规格，全部被真实证明模块 import 并有 `expect=reject` 规格变异。
- **反向变异**：`scripts/lean_spec_mutants.json` 扩到 99 条，覆盖每个规格（如把 `orScalar` 的 Bochvar 改成 K3、把 `notScalar` 改成恒等、把 `bitEquiv` 去掉对称、把 `FoldRefines.size_le` 改成严格小于、把 `IrCompileRefines.size_eq` 改成严格小于、把 `SimplifyRefines.size_le` 的选项条件改反、把 `IrEvalRefines.eval_eq` 的证明方向写反、把 `PackRowRefines.pos_set` 写错导轨、把 `MaskLutSpec.lutEntry` 极性写反、证明少填一行表、把 `RailSpec.noOverlap` 改松成 `True`、把 `TrytesSpec.tryteStates` 改成 242、把 `TrytesRefines` 长度引理填成 `byteCount` 本身、把 `RailBitsSpec.neg_bit` 的负号写反、把 `RailDotSpec.positiveWord` 与 `negativeWord` 对调、把 `BulkQuerySpec.ToBoolsRefines.pointwise` 改成恒 false、把 `CountUnknownsRefines` 计数加一、把 `EqRefines` 弱化成只比长度、证明丢掉 `TailZero` 参数、把 `FromBinaryRefines.tail_zero` 反成 `.True`、把 `tryWord` lane 等式反向、让 `lookup` 命中仍返回 `Unknown`、让 `eval_within` 成功值写成 `Unknown`、把报告条数改成 `passes.length + 1`、把语义传递的 `trans` 顺序调反、把 `EvalEnumSpec.digit` 的 `False` 改成 `1`、把真值表成功值改成空表、把编号累加初值加一、把 `maxEnumVars` 改成 `9`、把枚举真值表成功值改成空表、把枚举取值证明换成类型不匹配的长度引理、把 `AssignmentMetaSpec.variablesModel` 取成 `Prod.snd`、把 `SimplifyDerivedSpec.maxDepth` 改成 257、把指纹字节的 `False` 改成 49、把 `IrRoundtripSpec.toExprModel` 改死为 `none`、把常量节点改写成常量 0、把 IR 证书真值字符 `0` 改成 `1`、把 prove 变量槽 `x` 改成槽 1、把 modn 字母表哨兵 `A` 改成 1、把 emit 正文起止标记改成相同、把 spec 变量上限改成 9、把赋值数基数改成 2、把 `CorePackSpec.paddingOKBool` 恒置 true、把 `tritsPerByte` 改成 4、把 `byteCount` 向上多进一、把 `CorePackRefines` 负例证明写成恒等、把 `F3Mod3Spec.bitWeight` 的权重 2 改成 3、把 `sumMod3Words` 的 twos 权重改成 1、把 `residueToTernary` 的余数 1 映射改成 `Unknown`、把 `sum_mod3_congr` 的同余证明从模 3 改成模 2、把 `LimitsSpec.exprAllowed` 的合取改成析取、把 `stepCheck` 的深度判定减一、把 `checkVarsModel` 的 `>` 改成 `≥`、把 `LimitsRefines` 的成功方向接错、把 `resolveModel` 的冲突左右调反、让未使能驱动器泄漏 `drive`、把单驱动 lane 误记为冲突、把 `busResolve_refines` 的证明接到 `resolveDrivers_refines`、把 `sVar` 的 `var` 字节改成 `vas`、把 Skeleton 输出方向写反、把 `q4Bpr` 的 18 改成 17、去掉 Shape 负例矛盾、把 `Ratio` 零分母回退改成 `⟨1, 0⟩`、去掉零计数上界证明的 `succ`、把 `threadsOf` 下限钳制改成 `n + 1`、把 `workersOf` 加一引理强填 `rfl`、把 `Tri.ofClamped` 阈值改成 2、把乘法交换律强填 `rfl`、把空输入 scale 改成 `⟨0, 1⟩`、把非法 scale 证明填 `rfl`、把 f16 指数边界改成 `0x1E`、把 `simd_act_refines` 的契约字段顺序调反、把 f16 下溢边界改成严格小于、把 BenchRefines 契约字段顺序调反、把 finish 加宽删掉、把 IntervalRefines 字段调反、把自动选核阈值改成严格大于、把 GemvRefines 字段调反、把 `encNew` 子句初值改成 2、把 EncoderRefines 字段调反、把 `satisfiableClauses` 的 x 极性改成正、把 SymbolicRefines 字段调反、把 `tritsPerByte` 改成 5、把 FrameRefines 块码字段调反、把 PoolInternalsSpec 的 `shardChunk` 加一、把 `PoolInternalsRefines` 顶部字段调反、把 `BlockCodesSpec.hammingNew` 的 `r ≤ 4` 收紧成 `r ≤ 3`、把 `BlockCodesRefines` 的加位证明换成位合法性证明）；`scripts/lean_proof_triple.py --spec-mutation` 判定控制组通过、变异体被 Lean 拒绝。
- **公理审计**：`scripts/lean_choice_free.py` 的 `TARGETS` 扩到 47 个证明模块；既有 WSP 三文件仍严格只许 `{propext, Quot.sound}`，`BulkRefines` / `BulkOrRefines` / `BulkNotRefines` / `BulkQueryRefines` / `BulkApiRefines` / `PackRowRefines` / `MaskLutRefines` / `RailRefines` / `RailBitsRefines` / `RailDotRefines` / `TrytesRefines` / `CorePackRefines` / `F3Mod3Refines` / `LimitsRefines` / `TriStateRefines` / `SkeletonRefines` / `ShapeRefines` / `PoolRefines` / `PoolInternalsRefines` / `BlockCodesRefines` / `TritRefines` / `QuantScaleRefines` / `SimdScalarRefines` / `BenchRefines` / `IntervalRefines` / `GemvRefines` / `EncoderRefines` / `SymbolicRefines` / `FrameRefines` 因沿用 `BitVec.getLsbD`、列表/整数库引理或 if/decide 分支，`EvalRefines` / `EvalEntryRefines` / `EvalEnumRefines` / `EnumerateRefines` / `IrPassRefines` / `SimplifyRefines` / `IrEvalRefines` / `PipelineRefines` / `AssignmentMetaRefines` / `SimplifyDerivedRefines` / `IrRoundtripRefines` / `CheckerAnchorRefines` 因沿用 `IrCert.evalOp` / `IrSemantics` / 语义常量选择，额外只允许继承的 `Classical.choice`；`QuantRefines` / `EmitRefines` / `SpecCheckerRefines` 只依赖 `{propext, Quot.sound}`，任何自定义公理或 `native_decide` 仍判红。
- **证明覆盖矩阵与棘轮**：`scripts/lean_engine_matrix.json` 绑定每个引擎热路径的 source path、Spec、证明模块、refinement、三件套、变异与公理策略，并用可选的 `rust_anchors` 字段把条目接到真实 Rust 代码级锚点（`kind` 为 `test` 或 `kani`，校验文件、`#[test]`/`#[kani::proof]` 符号存在，Kani harness 还必须登记在统一验证入口 `verify.py` 的 `KANI_HARNESSES`）；`scripts/lean_engine_matrix.py --verify` 校验矩阵完整性、文档同步（`docs/engineering/ENGINE-PROOF-MATRIX.md`）与反向棘轮（`scripts/lean_engine_matrix_baseline.json`：删条目/改弱定理名/删变异/删 source/删 `rust_anchors`/放宽公理策略/新增 pending 缺口一律红）。当前 49 个覆盖项、0 个 pending；全部条目都绑定 `rust_anchors`：`crates/trit-ir/tests/ir_code_anchor.rs` 的有界语法穷举差分（559 条表达式 × 3 种代数 × 11 组赋值）、`crates/trit-ir/kani/proofs.rs` 的两条 Kani 代码级锚点（`ir_eval_matches_lean_model` 覆盖 `Ir::eval` 的节点分派，`eval_op_matches_lean_model` 覆盖 `ConstantFold` 的 `eval_op` 算子分派）、`crates/{trit-core,trit-ops,trit-eval,trit-machines}/tests/lean_model_anchor.rs`、`crates/trit-core/tests/core_pack_anchor.rs`、`crates/trit-core/tests/core_f3_mod3_anchor.rs`、`crates/trit-core/tests/core_limits_anchor.rs`、`crates/trit-core/tests/core_tristate_anchor.rs`、`crates/trit-ir/tests/skeleton_anchor.rs`、`crates/trit-ops/tests/lean_{shape,quant,pool,trit,quant_scale,simd_scalar,bench,interval,gemv,frame}_anchor.rs`、`crates/trit-ops/src/pool/lean_pool_internals_anchor_tests.rs`、`crates/trit-ops/src/{gf3,golay,ecc_packed}.rs` 的全空间/双平面对照 `#[test]`、`crates/trit-sat/tests/lean_{encoder,symbolic}_anchor.rs` 与 `trit-ops/src/simd.rs` 的代码级断言，以及 `cert_demo` / `emit_demo` / `spec_demo` 和 prove 变量表等检查器回归测试。其余条目持续覆盖 `crates/trit-eval/src/eval.rs` 的真值表/等价穷举与 `Assignment` 编号编解码/元数据、`crates/trit-ir/src/enumerate.rs` 的 `MAX_ENUM_VARS = 8` 枚举复核、`trit-ir::Ir::to_expr` 往返、`trit-ops/src/pack.rs`、`trit-core::pack` 的 5-trit/byte 线格式与 canonical padding、`trit-core::f3` 的 GF(3) `sum_mod3` / `dot_mod3`、`trit-core::limits` 的 `check_expr` / `checked_pow3` / `check_vars` / 默认常量、`trit-core::tristate` 的三态转换 / 多驱动冲突收集与总线解析、`trit-core::bulk::TriVec` 构造/单点/查询与相等契约、`trit-eval::eval` / `simplify` 派生 API 与 `Ir` 简化、`trit-ir::passes::Pipeline::{run, run_verified}`、`trit-machines` 的 vm/CA/graded/SNN 模型，以及 `trit-ir` 的 `cert` / `emit` / `spec` 检查器；本轮补齐 `trit-ops::bench`、`trit-ops::interval`、`trit-ops::gemv`、`trit-sat::encoder` / `trit-sat::symbolic`、`trit-ops::frame` ECC 帧协议（字节/hex/校验/补零分块/块级译码/帧级控制流）以及 `trit-ops::gf3` / `golay` / `golay_syn` / `ecc_packed` 块码（GF(3) 标量、Hamming/ExtendedHamming、三元 Golay 编码/伴随式/leader 查表、双位平面 5 路加法与 PackedHamming SECDED 控制流）的契约与锚点。
- **边界**：Lean 证的是模型层 refinement（`HeapVec` / `TriBit` / `Expr` 模型 ↔ 规格）；Rust 代码级证据由既有 Verus 锚点、Kani 有界代码级锚点（`trit-core` 3 条 + `trit-ops` 7 条 + `trit-ir` 2 条，均在 `scripts/verify.py --engine kani` 登记并由 CI `kani.yml` 执行）、`trit-sat`/`trit-bdd`/全枚举复核与 bridge 测试承担。`SimplifyRefines` 的交换律规范化用结构键代替字符串 `to_infix` 键（只覆盖交换顺序），语义常量检测抽象为 `semanticConst?`（只证明检测到常量后折叠可靠）；`IrEvalSpec` 用变量下标列表模型代替 Rust 字符串变量名查找与 `check_expr` 限额；`PackRowSpec` 把 64 位位平面建模为 `Nat → Word64`，Rust 侧 `Trit` 合法性、切片长度与 `bpr` 边界由调用方前置条件及单元测试承担；`RailSpec` 把 `Rail::from_planes` 的 `Vec<u64>` 建模为 `List Word64`，不建模分配器与 `Vec` 堆布局；`RailBitsSpec` / `RailDotSpec` 分别把 `from_trits` / `to_trits` 与 `dot` / `dot_scalar` 的 `Vec<u64>` 字序列建模为 `List Word64`，以 `RailFromPlanesRefines` 的合法双导轨为前提，不建模分配器与 SIMD 发射顺序；`TrytesSpec` 以 `validTrits` 前提承接 Rust `Trit` 取值合法性，`encode` 的 `code as u8` 截断由 `encodeChunk_lt_states` 证明不会溢出；`CorePackSpec` 建模 `trit-core::pack` 的线格式、错误枚举、稀疏尾部 padding 与 `Packed5` / `Packed5Vec` 索引语义，不建模 `Vec` 分配与 `EXPAND` 查表构造；`F3Mod3Spec` 把 `trit-core::f3` 的双位平面建模为 `List Word64`，`sum_mod3` 的 `unknowns` 缺失按零平面、`dot_mod3` 以 `x1.length = w1.length` 承接 Rust `assert_eq!(len)`，不建模 `TriVec` 分配与 `Vec` 堆布局；`LimitsSpec` 用 0-based 深度偏移与粘性错误状态建模 `check_expr` 的显式栈，只约束成功/错误分类与实际超限原因、不把栈弹出顺序与先报深度还是节点数当作语义，`checkedPow3Model` 对 `n > u32::MAX` 只证明必然溢出而不建模 `u32::try_from` 截断，`check_vars` 的去重变量数沿用 `EvalEnumSpec.variablesOf`；`TriStateSpec` 建模 `resolve` / `resolve_all` / 转换 / `TriStateDriver::output` / `resolve_drivers` / `TriStateBus::resolve` 的纯状态机，不建模 `Display` / serde 与 `Vec` 分配，`resolve_drivers` 以非高阻数量是否 ≥2 判冲突并与单条 `resolve` 的兼容规则区分；`MaskLutSpec` 把 256×8 `MASK_LUT` 建模成 `Nat → Nat → Int` 函数表，行号由 `& 0xFF` 保证在表内，不涉及 AVX2 浮点累加顺序；`BulkQuerySpec` 以 `Canonical`（字数正确、两平面不重叠、尾部清零）为前提，`to_bools` / `count_unknowns` 的整字检查与有效位口径靠 `TailZero` 对齐，`heapEq` 对越界字按 0 读取仅用于证明辅助，不建模 `Vec` 分配与 `&mut self`；`BulkApiSpec` 以 `Packed` 位平面模型承接 `try_from_binary` / `from_bools` / `from_ternary` / `try_get` / `try_set` / `try_word`，`Vec` 容量/扩容分配与 panic 入口（`unwrap`）不在模型内；`EvalEntrySpec` 用有序列表模拟 `Assignment` 的字符串查找/覆盖，`eval_within` 只建模深度/节点数预算而不约束 `check_expr` 遍历次序；`PipelineSpec` 只建模成功路径上的 pass 编排与报告，`run_verified` 的复核器和 CSE 节点表压缩分别由 Kani/差分测试与 `IrPassRefines.cse_refines` 覆盖；`EvalEnumSpec` 的 `Assignment` 数字约定为 `F/T/U = 0/1/2`，`EncodeRefines` 只覆盖 `vars.length ≤ 40` 的 `u64` 域，`truth_table` / `equivalent` 的模型复用标量 `evalNamed` 契约而不重证 64 路位并行；`EnumerateSpec` 的数字约定为枚举器的 `F/U/T = 0/1/2`（与 `trit-eval::Assignment` 不同），`irEquivalentModel` 只在 `MAX_ENUM_VARS = 8` 预算内要求反例完备，且不重证 `Ir::eval`；Rust 真值表枚举完备性、变量预算与代码级 IR 实现由单元/差分测试负责。 `CheckerAnchorSpec` / `EmitSpec` / `SpecCheckerSpec` 固定 IR cert/prove/modn 检查器的格式哨兵、C/Lean 产物方言与 `.tspec` 枚举预算契约，不重证整份 Rust parser；检查器端到端行为由 `cert_demo` / `emit_demo` / `spec_demo`、prove 变量表回归测试与 `scripts/{ir,prove}_align.py` 对拍锚定。`trit-machines` 的 vm/CA/graded/SNN 模型覆盖直线 VM、CA 规则/步进、graded 投票与 SNN 阈值/整除统计，汇编器与 CLI 胶水仍按 baseline waiver 处理。`EncoderSpec` 建模 dual-rail 编码器状态、真值表与断言子句、`encoding_size` 规模公式，不建模 `varisat` 求解器/变量字符串表与真实子句写入顺序；`SymbolicSpec` 建模模型解码、追加约束、假设文字与 `MonotoneDown` 下的对偶最小化循环，不建模 SAT 求解器的增量假设状态、模型枚举顺序与内存分配；这些由 `lean_encoder_anchor.rs` / `lean_symbolic_anchor.rs` 与现有 `symbolic.rs` 回归测试承担。`PoolInternalsSpec` 用 `usizeMax = 2^64-1` 的饱和乘加建模 `shard::of`，用函数边表与归纳 `Path` 建模等待图（`remove` 只清计数、locked 位粘滞到边删除），用纯状态机建模 `backoff`/`nested`/`worker_loop`/`run_lock`，不建模真实线程调度、原子内存序、loom 交错、spawn 失败的内核原因与裸指针解引用；这些由 loom 测试、单元测试和调用方 `unsafe` 契约承接。`BlockCodesSpec` 把 GF(3) 标量运算、Hamming/ExtendedHamming 与三元 Golay 的编码零伴随式、单/双错查表和 SECDED 控制流建模为纯定义；Hamming 表覆盖、Golay 243 项 leader 覆盖与单/双错伴随式关系作为 `ValidHamming` / `Golay.ValidCode` 接口前提，具体列构造、全码字空间与表双射由 `gf3.rs` / `golay.rs` 的全空间 `#[test]` 锚定；`EccPacked` 建模双位平面合法性与 GF(3) 加/减法、Golay 6+5 分块查表/打包以及 PackedHamming 逐行伴随式与 SECDED 分支，分块表与标量语义一致性由 `ecc_packed.rs` 的对照测试钉住，不建模 `u16`/`u64` 掩码之外的 Rust 位宽与内存布局。`DratCert` 建模 `trit-sat` 的 RUP/RAT/删除规则语义并证 `checkOK_sound`（检查器接受 ⇒ 活跃 CNF 不可满足），不建模 DRAT 文本解析、`i32`/变量越界检查与预算；该模型是规则语义证明，Rust 检查器由 `crates/trit-sat/tests/lean_unsat_anchor.rs` 逐例对拍，不是代码级 refinement。

## 4.2 浏览器前端（`playground/` / `trit-wasm`）

前端不走 Lean/Verus 证明，而走「共享纯 Rust API + 真实浏览器差分 + 反向变异门」：

- `crates/trit-wasm/src/api.rs` 与 `api_belnap.rs` 是唯一实现；`exports.rs` 的 JS 导出只做薄封装；
  宿主目标上的 `examples/frontend_oracle.rs` 复用同一 API，保证原生 oracle 与浏览器 WASM 的错误文案一致；
- `node playground/verify/cli.mjs --repeat 2 --mutation` 在真实 headless Edge/Chrome 里按自动发现
  的多浏览器矩阵跑 111 条差分语料、600 条固定种子模糊语料与 29 个场景（显式条件等待、不做固定 sleep），包含
  3 条固定种子随机交互序列的状态机/LTL 不变量、Tab 焦点/无障碍审计、CDP 无障碍树审计、页签方向键/Home/End
  与 roving tabindex 及纯键盘端到端工作流、慢加载闸门与就绪前快捷键/早交互竞态、6 个响应式视口布局不变量、
  WCAG 1.4.12 文本间距放大后 5 个状态的溢出/裁剪/重叠审计、未受信输入 HTML/脚本载荷的纯文本渲染与零 DOM 注入审计、
  4 个输入框通过 CDP `Input.imeSetComposition` 模拟的输入法组合态与 Ctrl+Enter 竞态审计、
  打印媒体（794×1123 A4）白底深字主题、文本对比度、长结果换行、截图亮度与 `Page.printToPDF` 有效 PDF 审计、
  强制颜色高对比度（CDP `forced-colors: active`）系统色对比度、选中页签粗体/边框非颜色线索、加载禁用按钮虚线不透明、
  焦点轮廓与截图像素差分审计、
  字段级错误语义（`aria-invalid`/`aria-describedby` 与 CDP AX `invalid`/`description` 按出错字段精确关联、成功与切换清除）审计、
  页签激活语义（重选当前页签幂等保留草稿与错误态、真实切换清空旧 meta/结果且不推进序号）审计、
  结果命名活区语义（`role=region`/`aria-live=polite`/`aria-atomic=true`、CDP AX `live`/`atomic` 与 `description` 跟随 meta）审计、
  WCAG 文本/焦点对比度与截图非空白/状态差分视觉审计、性能预算；核心套件 2767 项检查/轮；
  再用 59 个单点缺陷变异（含随机交互才捕获的 exprB 默认值缺陷、键盘焦点轮廓缺陷、只被无障碍树捕获的 aria-hidden 缺陷、
  只被响应式布局捕获的窄屏媒体查询缺陷、只被视觉场景捕获的占位符/错误状态/焦点环低对比度与渲染覆盖层缺陷、
  只被纯键盘工作流捕获的页签键盘/roving tabindex/报错焦点缺陷、只被慢加载场景捕获的加载态误报/就绪前快捷键无门控/提前 ready 缺陷、只被胶水失败场景捕获的胶水失败误报就绪缺陷、
  只被文本间距场景捕获的状态栏固定高度裁剪/强制不换行截断缺陷、只被未受信内容场景捕获的状态文案与异常提示 `innerHTML` 注入缺陷、
  只被输入法场景捕获的组合期间无守卫/只拦 `Process` 键/只拦 `exprA` 缺陷、
  只被打印媒体场景捕获的打印主题失效/结果不换行/按钮深色背景/选中页签低对比度缺陷、
  只被强制颜色场景捕获的选中页签退化/只靠颜色区分/焦点轮廓消失/禁用态透明度弱化缺陷、
  只被字段错误语义场景捕获的缺少 invalid/缺少 describedby/赋值错误标错字段/旧标记残留缺陷、
  只被页签激活场景捕获的重选重置草稿/重选清除错误/切换残留结果/切换残留 meta 缺陷、
  只被结果活区场景捕获的缺 aria-live/live=off/缺 aria-atomic/不关联 meta/缺名称/角色非 region 缺陷）和
  2 个 oracle 篡改控制（预置语料与模糊语料各一）做反向证明，恢复原站后要求重新全绿；
- 页面覆盖三值求值/真值表/等价、Belnap 求值/真值表/等价（含反例）与网表 ATPG 面板；
- 前端对加载失败做显式状态（`body[data-wasm="error"]` + 禁用按钮）：JS 胶水 404 显示 `JS 胶水加载失败：…`
  且不请求 `.wasm`，`.wasm` 404 显示 `WASM 加载失败：…`，分别有故障注入场景验证；
- 覆盖边界止于交互状态机不变量、键盘页签与纯键盘工作流、本地回环慢加载闸门与就绪前交互门控、WCAG 文本间距放大后的几何/裁剪不变量、未受信输入的纯文本渲染与 DOM 注入检查、CDP 模拟的输入法组合事件与 Ctrl+Enter 竞态、CDP 打印媒体模拟与有效 PDF 输出、CDP 强制颜色模式模拟与非颜色状态线索、字段级错误属性与 AX 错误描述关联、页签重选幂等与切换清空过期输出、结果命名活区与 AX 上下文关联、视觉对比度/状态样式/截图像素存在性与宽松性能预算；跨平台像素基线、
  真实屏幕阅读器、真实 IME 候选窗与上屏引擎、真实打印驱动与分页细节、真实高对比度主题切换与自定义调色板、真实带宽/丢包与多标签页竞态、高并发压测未纳入，浏览器引擎/WASM 核心 sound 由规范与仓库 Lean/Verus 锚点负责；
  细节与论文依据见 [`FRONTEND-VERIFICATION.md`](FRONTEND-VERIFICATION.md)。

## 5. 覆盖范围（已证 / 未证）

覆盖范围（Verus 侧 `scripts/verify.py` 报 188 verified（含单点操作）；Lean 侧
`interop/lean/Trit/Bulk.lean` 新增 35 条定理）：

- K3：`!` 对合、`&`/`|` 交换与 De Morgan、`teq` 自反/互补、`rank` 单射、
  `table` 与 spec 一致；
- Ł3：格序 `∧/∨`、强加/强合交换、`U⊕U=T`、`U⊗U=F`、`U⇒U=T`、De Morgan、
  等价自反；
- B3：毒值吸收、`∧/∨` 交换、De Morgan、`U⇒U=U`；
- B4：双轨往返、否定对合、De Morgan、结合/分配/吸收、`xor=¬equiv`、
  consensus/gullibility 交换、conflation 对合与知识序 De Morgan；
- 位平面 `TriBit`：`not`/`and`/`or` 的 Verus 逐位等价（`bits/proofs.rs`）；
- 位切片向量 `TriVec`：`not`/`and`/`or`（K3·Ł3 格序与 B3 毒值）的整向量等价
  （`bulk/proofs.rs` + `point/proofs.rs`，累计 188 verified）与 `tests/bridge_bulk.rs`
  `tests/bridge_point.rs` 对拍；
- 位切片向量单点操作：`get`/`set`/`from_ternary` 的视图等价（`point.rs` 的
  `set_at_spec` / `prefix`），以及 `tests/bridge_point.rs` 中 get/set/from_ternary
  与主库的对拍；

未验证（明确缺口）：

- IR pass 的等价：`trit-sat` 证书路径（varisat 产出 CNF+DRAT，交给不调用 SAT 求解器的独立 RUP/RAT 检查器逐条复算；`trit_ir::oracle::equivalent` 对外返回可再次复核的证书） + `trit-bdd` 第二条求解器 oracle，加 ≤8 变量的 `3^n` 全枚举复核；
  三者都是代码级证据；`Ir::eval` / `from_expr` 的模型层 refinement 已由 `IrSemantics` + `IrEvalRefines` 纳入引擎证明矩阵，并有 Rust 代码级锚点：`crates/trit-ir/kani/proofs.rs` 的 Kani 有界证明（`Ir::eval` 节点分派与 `eval_op` 常量折叠算子分派）加 `crates/trit-ir/tests/ir_code_anchor.rs` 的 559 条有界语法穷举差分（覆盖 `from_expr`、`eval`、`ConstantFold`、`Cse`、`Simplify`）；`String::clone` / `Vec` / `HashMap` 的完整堆路径未进入 Kani 无界证明；
- `.tspec` 前端：解析 `algebra` / `circuit` / `assert equiv`，实参按形参替换后复用同一条 IR
  路径与全枚举复核；同一份规格还能生成 C 片段与 Lean 定理，两个目标都在**生成时**把正文
  读回、重建 IR、再枚举一次（不等价就不落文件）。示例 `crates/trit-ir/examples/maj3.tspec`，
  `examples/tspec_emit.rs --check` 会在本机有 `cc` / `lean` 时真编译、真证明；
  构件本身的可信度仍取决于 C 编译器与 Lean 内核，不在本仓库的证书范围内；
- IR 证书（`trit ir cert` / `trit ir check`）：证书文本只写**能重算的输入**——变量表、每个
  节点的算子与子节点下标、根、`3^n` 真值串；`check` 重建 DAG、校验 arena 不变量与变量表，
  再重算真值表逐位比对。它判的是“证书与这份 DAG 对不上/被改过”，**不判**生成者当初
  有没有算错别的，也不覆盖 C 编译器与 Lean 内核；路径写 `-` 时从标准输入读，走的是同一条
  复核代码，差别只在入口（省掉中间文件，不影响判定）；一次给多份路径时同样逐份走这条代码，
  只是把「通过/失败」改成逐份一行并在末尾汇总，任一份失败整体退出 1——批量不放松任何单份判定；
  路径也可以写在一份清单里（`--manifest`，每行一份、`#` 注释、相对路径按清单所在目录解析），
  清单只负责展开成同一串路径，判定的还是同一条复核代码；CI 每次 PR 用
  `scripts/cert_manifest_gate.py` 走一遍生成 → 写清单 → 按清单复核 → 篡改一份必须整批退 1；
  清单里 IR 三份之外，prove 侧七类都上了清单：整数展开、模 n 展开、整数证伪（`--int` 退 2 也照落
  证书）、赋值反例（`kind=witness`）、规范形（`kind=rational-normal-form`）、判等等价与判等
  不等价（`kind=rational-equivalence`）；六类篡改（展开系数、证伪点名的系数、反例赋值点、
  规范形系数、判等项表、判等反例值）各自整批退 1 并只点名被改的那一份；
  Lean 锚点（`lean/TritFormal/IrCert.lean`）只从证书文本独立解析、独立重算，`scripts/ir_align.py`
  把它的输出与 Rust 检查器逐字比对——两套实现不共享解析代码，同一个解析 bug 不会让两边一起错；
  比对对象既包括仓库里的 11 份固定语料，也包括运行期用 `trit ir cert` 现写的 9 份（三个代数、
  括号与优先级、常量、单双目），后者压的是**写入器打印出来的文本**，语料本身压不到这一侧；
  每份证书比四列：路径、代数、真值串、节点表视图（`var:a;and:0,1`）——最后一列由 Lean
  从**解析后的结构**重排，两侧真值相同但结构理解不同（比如把 `xor` 认成 `and`）也会判红；
- `trit prove` 的整数/有理展开证书（`kind=expansion`）同样有 Lean 锚点
  （`lean/TritFormal/ProveCert.lean`）：Lean 侧自带多项式引擎与语句解析器，只从证书文本
  读变量表、两侧语句与两张展开表，重新展开后与证书记录逐项比对；含除法时按有理式
  交叉相乘，`a/b ≡ c/d` 比的是 `a*d` 与 `c*b`，分母恒为零的语句直接拒。`scripts/prove_align.py`
  用 `trit prove --cert` 现写 16 份证书（双目、括号与优先级、三元、带系数常量、九项展开、
  `1/x+1/y`、`(x^2-1)/(x-1)`、`(x+1)/(x-1)`、减法、连除、稀疏变量 `z+1`、`y*z+1`），
  把证书里的表压成规范形后与 Lean 输出逐字比对。反证：改证书里任一系数 ⇒ Lean 判「交叉相乘后不一致」，rc=1；
- 整数证书的**变量表与强度**从这一版起也复核：`field.vars` 与 `certificate.vars` 都只是
  写证书的人的说法；指数向量的槽位固定对应 `x=0 / y=1 / z=2`，变量表按名字登记实际出现的
  变量，不再按列表位置重排槽位（否则 `z+1` 这类稀疏变量证书会把 z 错认成 x）。
  复核器按 `int/judge.rs` 同一套办法重算（两侧交叉相乘后出现过的变量、按名字排序），
  要求两处记录都与它逐字一致；`strength` 必须是 `integer`（Z 上没有模数可弱化，写
  `modn`／`none` 不是更保守，是没有意义的说法）。`ProveCert.lean` 的同一处锚点也对账：
  两侧 `vars` 必须相等、`strength` 必须是 `integer`、`field.vars` 里每个变量都得在一侧
  展开中真的出现（多写的变量等于给指数槽乱贴名字），且只允许 `x/y/z`、不重复。反证：把
  `certificate.vars` 改成 `["x","y","z"]` ⇒ 「certificate.vars 与重算的变量表不一致：
  证书 ["x","y","z"] / 重算 ["x","y"]」、Lean「certificate.vars 与 field.vars 不一致」；
  改名成 `["x","w"]` ⇒ Rust 同上、Lean「未知变量 y」；`strength` 改 `modn` ⇒ 两侧都报
  「应为 integer」；稀疏 `z+1` / `y*z+1` 证书现也通过并纳入 `scripts/prove_align.py`；
- 整数证伪证书（`verdict=refuted`，`trit prove --int` 证伪时退 2 但照样落证书）从这一版起
  也带 `certificate`（两张展开表）与 `counterexample = {kind, term, lhs, rhs}`：`--check`
  先逐项复算两张表、再按指数向量字典序找第一个系数不同的项，要求它就是证书点名的项、
  两个系数也与记录一致（此前这类记录没有 `certificate`，`--check` 直接判「不是证书」）。
  `ProveCert.lean` 的 `parseRefuted`/`verifyRefuted` 用同一套多项式引擎独立复算，
  `scripts/prove_align.py` 现写 4 份（`(x+1)^2` vs `x^2+1`、`(x-y)^2` vs `x^2+y^2`、
  `1/x` vs `1/(x+1)`、`(x+y)^2` vs `x^2+y^2`）。反证：改证书里的系数 `2→3` ⇒
  「左侧交叉相乘后不一致」；把 `counterexample.term` 改成 `[2,0,0]` ⇒
  「反例项不一致：重算 1,0,0 / 证书 2,0,0」；只改 `counterexample.lhs` ⇒
  「反例左侧系数不一致：重算 2 / 证书 3」；
- 模 n 证书（`kind=modn-expansion`）另有 Lean 锚点（`lean/TritFormal/ModNCert.lean`）：
  只读模数、`form=cross`、变量表与 `[[指数...], "系数"]` 项表，系数按 base64url 6 bit
  变长编码解码，指数缺位补零，语句先交叉相乘、再在 `Z/nZ` 上展开后与证书记录比对；
  `--mod-n` 证成时证书只有左侧一张表，自动降级证书的两张表都要对上。现写 8 份
  （含 2 份除法、1 份减法）。反证：把一份证书的系数 `2` 改成 `3` ⇒ 「模 7 交叉相乘后
  左侧不一致」；只改 `certificate.modulus` ⇒ 「与 field.modulus 不一致」；
- 模 n 证书的**变量表与环名**从这一版起也复核：模展开表的指数槽位同样固定
  `x=0 / y=1 / z=2`，`field.vars` 按名字登记实际出现的变量，不再按列表位置重排槽位；
  `field.ring` 又拿同一份变量表拼出来。复核器按 `judge` 同一套重算（两侧交叉相乘后
  出现过的变量、去重、排序），要求 `field.vars` 与它逐字一致；`field.ring` 要么只写模数，
  要么把同一份变量表也拼进去——拼了就必须拼对。单模证成、单模证伪、多模证成三条路径共用
  这一份复核。反证：`field.vars` 改成 `["x","y","z"]` ⇒ 「field.vars 与重算的变量表不一致：
  证书 ["x", "y", "z"] / 重算 ["x", "y"]」；`field.ring` 改成 `Z/5Z[x,w]` ⇒ 报
  `field.ring` 不一致；多模证书把 `field.ring` 改成 `Z/5Z×Z/7Z[x,w]` 同样被拒；
  `ModNCert.lean` 的锚点也跟上了：`field.ring` 必须与「模数 + 变量表」拼出来的写法一致，
  变量表只允许 `x/y/z`、不重复，每个名字都得在其固定槽位的某张表里真的用到、表里用到的
  槽位也不能超出变量表。反证：给 `field.vars` 添一个 `z` ⇒ 「变量 z 在任何一张表里都没出现」；
  `field.ring` 改成 `Z/5Z[x,w]` ⇒ 「证书里的 field.ring 与变量表不一致：
  Z/5Z[x,w]／重算 Z/5Z[x,y]」，多模的 `Z/5Z×Z/7Z[x,w]` 同理（门禁：`scripts/prove_align.py`）；
- 模 n 的证伪证书（`verdict=refuted`，`--mod-n` 与自动流水线的模预筛共用一份形状）
  从这一版起也带 `certificate`：两张模展开表 + `counterexample = {kind, modulus, term, lhs, rhs}`。
  `--check` 先逐项复算两张表（与证成同一条交叉相乘口径）、再按指数向量字典序找第一个
  系数不同的项，要求它就是证书点名的项、两个系数也与记录一致，`counterexample.modulus`
  还必须等于 `certificate.modulus`。`ModNCert.lean` 的 `parseRefutedCert`/`verifyRefuted`
  用同一套引擎独立复算；`scripts/prove_align.py` 现写 4 份（`(x+1)^3` vs `x^3+1` @7、
  `(x-y)^2` vs `x^2+y^2` @5、`1/x` vs `1/(x+1)` @7、`(x+y)^2` vs `x^2+y^2` @11）。
  反证：改左侧表的一项系数 `3→4` ⇒ 「证书里的左侧展开表与复算结果不一致」／
  「模 7 左侧展开表不一致」；把 `counterexample.term` 改成 `[2,0,…]` ⇒
  「反例项不一致：重算 1,0,0 / 证书 2,0,0」；只改 `counterexample.lhs` ⇒
  「反例左侧系数不一致：重算 3 / 证书 4」；
- 多模证书（`kind=modn-multi`，`moduli` 一列 + `lhs` 按模数排成表数组）走同一份
  Lean 锚点：`certificate.moduli` 与 `field.moduli` 必须一致，表数必须等于模数个数，
  每个模数各重算一次、各比一张表；含除法的语句同样先交叉相乘再逐模比对（现写 4 份多模，含 1 份除法）。反证：
  改第二张表的系数 `3→4` ⇒ 「模 7 交叉相乘后左侧不一致」（门禁：`scripts/prove_align.py`）；
- 强度标注（`certificate.integer_bound` 与顶层 `strength`）从这一版起也复核：单模按模数、
  多模按模数乘积判「够不够小」；证书里记了界，就必须与复核器重算的界相等、且 `strength`
  写成 `integer`，记 `null`（或干脆不写）只算「claim 模下相等」——自动降级证书就这么落，
  不判红。Lean 侧 `checkClaim` 拿不到表达式树的形状（它只有展开后的多项式），所以只能验
  「记录 ≥ 实际 1-范数之和，且记录 < space」：这正好是「整数恒等」成立所需的那条，
  过度声称会被拒，保守方向放行。反证：单模界 `8→9` ⇒ Rust「integer_bound 与重算的界
  不一致」；`strength` 从 `integer` 改 `modn` ⇒ 「strength 与 integer_bound 不一致」；
  多模界 `16→99` ⇒ Rust「不一致」、Lean「integer_bound=99 不小于 35」（门禁：`scripts/prove_align.py`）；
- `lean/TritFormal/IrSemantics.lean` 把树形 `Expr` 编译成线性节点表：`compileFrom` 以**绝对下标**
  产出追加表与根下标，`run` 按同一套 `IrCert.Node` / `IrCert.evalOp` 求值，`compileFrom_correct`
  证根节点的值恒等于 `evalExpr`（对任意代数、任意赋值、任意已有前缀），`compile_correct` 是
  从空表起步的特例。这条定理压的是「编译不改语义」，与 `IrCert.lean` 的「两套实现算得一样」
  互补。反证：把 `bin` 的根下标改成 `ra` ⇒ 主定理在 `nth?` 主元处证不出。
- `lean/TritFormal/IrFold.lean` 在编译前先折常量：`fold alg` 自底向上把「孩子全为常量」的
  节点折成常量，二元算子按传入代数取真值表（k3、l3、b3 不同表，不能共用一套）；`evalExpr_fold`
  证折叠不改语义，`compile_fold_correct` 证折叠后再编译仍与原表达式同值。`enc` 与 `code` 互逆
  把真值落回 `const` 的 `0/1/2` 编码。反证：把 `bin` 的两个孩子交换 ⇒ helper 引理全过，
  主定理 `bin` 分支证不出。
- `lean/TritFormal/IrCse.lean` 做公共子表达式消除：`go` 带一张「表达式 → 根下标」的线性记忆表，
  命中就复用已发射的节点，未命中才追加；`Sound` 不变量要求每个登记项的下标落在表内、读出的值
  等于该表达式的值，`memo_go` / `memo_subset_go` 保证编完的表达式一定登记、记忆表只增不减，
  `go_correct` 对表达式归纳（`bin` 分支用 `getD_run_mono` 把左子树的值带进右子树编译后的表），
  `compileCse_correct` 从空表起步收口；`exprSize` 数树节点，`compileFrom_length` 证逐节点展开
  正好发 `exprSize` 个，`go_length_le` 证 `go` 最多为每个树节点发一个（命中不增长），
  `compileCse_length_le` 收口成「CSE 表不比逐节点展开长」。反证：把 `bin` 的记忆键写成
  `bin op b a`（孩子写反）⇒ `memo_go` 的 `bin` 分支证不出；语义上 `implies T F` 与 `implies F T`
  会被并成同一个下标；`addNode` 改成一次追加两个节点 ⇒ `addNode_root` 的
  `getD_append_singleton` 立刻失配，长度界也不再成立——「一次未命中只发一个节点」是前提。
- 反例证书（`kind=witness`，`trit prove` 证伪时退 2 但照样落证书）走
  `lean/TritFormal/WitnessCert.lean`：只读点 `{x,y,z}`、两侧语句与记录的**两个原文字符串**，
  把点代进去按有理数重算（分子、分母各自求值后约到最简、分母恒正），要求重算值的
  打印形式与记录逐字相等、且两侧确实不相等；`certificate` 与
  `counterexample` 两份记录也必须一致。点仍是整数格点，记录值可以是分数
  （`1/2`、`-1/2`），含 `/` 的语句因此也能出反例。`scripts/prove_align.py` 现写 6 份反例
  （`(x+1)^2` vs `x^2+1`、`(x+y)^2` vs `x^2+y^2`、`(2*x+1)^2` vs `4*x^2+1`、
  `(x+2)^3` vs `x^3+8`、`1/x` vs `1/(x+1)`、`1/(x-2)` vs `1/(x-1)`），
  比对规模到 16 整数/有理 + 4 整数证伪 + 9 单模 + 4 单模证伪 + 4 多模 + 6 反例 + 8 规范形 +
  13 判等 = 64 份。反证：
  改任一份的左侧记录值 ⇒ 「证书与反例记录不一致」；把分数反例的左侧记录值 `1→2` ⇒
  「左侧值不一致：重算 1 / 证书 2」；把点改成两侧相等 ⇒
  「证书声称反例，但代入后两侧都等于 …」；
- 规范形证书（`kind=rational-normal-form`，`trit prove --normalize` 落盘）同样有 Lean 锚点：
  `ProveCert.lean` 的 `parseNormalize`/`verifyNormalize` 只从证书文本读 `statement.lhs/rhs`、
  顶层与 `certificate` 内的变量表（只允许 `x/y/z`、不重复、≤3 个）和两张稀疏项表，核对顶层
  重复字段与证书内一致、分母非零，并用同一套多项式引擎验证 `lhs*den = num*lhs.den`、
  `rhs*den = num*rhs.den` 以及两侧交叉相乘恒等。变量槽位固定 `x=0 / y=1 / z=2`，`vars` 只作
  出现变量白名单，不按列表位置重排。`scripts/prove_align.py` 现写 8 份规范形证书
  （单变量约分、多变量约分、整数内容、互素保持、高次展开、稀疏 `z+1`、`(z^2-y^2)/(z-y)`），
  与 Lean 输出逐字比对；反证：把分子项表系数改一位、把右侧规范形原文改成 `x + 999`、把稀疏
  证书的 z 槽挪到 y 槽，Lean 锚点都必须拒绝（`prove_align.py` 在同一轮自动跑三份反向注入，
  任一被放过即整条门禁判红）。最小性（GCD 已约尽）不在 Lean 侧重算，由 Rust `--check` 从原
  表达式重算规范形文本与项表保证——两侧锚点范围写清，不拿等式验证冒充规范最小性证明；
- 双表达式判等证书（`kind=rational-equivalence`，`trit prove --normalize LHS RHS` 落盘）新增
  Lean 锚点 `lean/TritFormal/EquivCert.lean` + `lean/scripts/equiv_vectors.lean`：只读证书文本，
  核对顶层与 `certificate` 内 `left_*`/`right_*` 重复字段、`equal` 与 `verdict` 一致，对两侧
  分别验证原表达式 = 规范形项表且规范形文本 = 同一有理式；`equivalent` 要求两侧规范形项表逐项
  一致，`different` 要求两侧项表不同且用非负整数反例点自行代入两侧原表达式重算，核对分母非零、
  记录值逐字一致且两侧不等。`scripts/prove_align.py` 现写 13 份判等证书（7 等价、6 不等价，
  含稀疏 `z+1` vs `y+1`、约分、可再约分、`x*(x-1)*(x-2)` 反例在 `x=3`）；反向注入三份篡改
  （改一侧项表、改反例记录值、把等价改判不等价）Lean 全部拒绝。两侧判等协议与 `--check`
  在 `crates/trit-cli/src/prove/normalize_equiv.rs` 中单独比对重复字段与反例；
- SIMD 路径与标量路径等价（见 §7 的分层口径）；
- 并发、`unsafe`、内存模型；
- Verus 自身、z3 模型、Rust 编译器的可信基。

交叉相乘的判据：语句含除法时，两侧分母的模展开须是**非零多项式**（零点落在定义域外，
`a/b = c/d` 比的是 `F_p(x)` 上的有理函数恒等），模数须是素数。实测 `1/(x+1)=1/(x+1)` 模 5
退出码 0（非常数分母照旧过）；`1/2=1/2` 模 6 退出码 1，报文「交叉相乘只在模素数下等价；
6 不是素数」；分母恒为零的证书（生成侧不产 `1/(x-x)`，拿正常证书改语句造一份）复核退出码 1，
报文「左侧分母在模 5 下恒为零，证书没有意义，拒复核」；
`1/2*(x+y)^2 = 1/2*(x^2+2xy+y^2)` 模 5 退出码 0，报文「复核通过：Z/5Z 模展开，完整表 3 项」。

## 6. 路线图

1. **M1（本文件）**：K3 标量锚点 + bridge + CI。
2. **M2（落地）**：Ł3 / B3 / Belnap 四值的 spec、代数律与 bridge。
3. **M3（落地）**：`verus/src/k3_impl.rs` 复制主库 `value.rs` 的 K3 实现体，
   由 `scripts/check_k3_impl.py` 逐字比对，再用 Verus 的 `ensures` 验证该实现；
   `table ≡ spec` 的 bridge 降级为冗余检查。位平面/批量路径与单点操作
   已完成（188 verified，`python3 scripts/verify.py --only verify` 复算）；
   padding 掩码已由 `verus/src/bulk/padding.rs` 建模并证明（输入 `padded` ⇒ 输出 `padded`）；
   剩余：SIMD 口径（见 §7）。
4. **M3.5（落地）**：Lean 第二个锚点——`interop/lean/Trit/Bulk.lean` 证单点操作
   与平面公式；bulk 数据桥（`vectors/bulk.json` + runner profile）与
   `#print axioms` 公理审计是下一轮。
5. **M3.6（落地）**：Lean 的 `TritFormal.Ir`：`eval_compile`（`Expr → IR` 保语义）第一刀已
   落地——`lean/TritFormal/IrSemantics.lean` 把树形 `Expr` 编译成线性节点表（`compileFrom`，
   根下标取绝对下标），`compileFrom_correct` 证根节点值恒等于 `evalExpr`；结构引理
   `run_length` / `run_append` / `getD_append_singleton` / `getD_append_of_lt` / `nth?_getD_eq` /
   `getD_run_mono` / `compileFrom_bounds` 同文件。第二刀 `IrFold.lean` 证常量折叠保语义
   （`evalExpr_fold`、`compile_fold_correct`）；第三刀 `IrCse.lean` 证 CSE 保语义（`compileCse_correct`，
   记忆表复用已发射节点）与「表不更长」（`compileCse_length_le`）。反证：`bin` 根下标改成 `ra`、
   交换 `bin` 孩子、把 `bin` 记忆键写反、一次追加两个节点，各自让对应定理证不出。M3.6 三刀齐。
6. **M4（进行中）**：统一入口 `trit-verify`。M4.1 已落地 schema v1 报告
   与 `scripts/verify_report_gate.py`：每项带
   `required/status/reason/metrics`，`required` 非 `pass` 与任何 `fail` 判红，`skip`
   必须登记在 `.github/verify-skip-allow.txt`；M4.2 已接 Kani：
   `crates/trit-core/kani/proofs.rs` 三条 harness（`not_involution` / `and_commutes` /
   `de_morgan`，三套代数，输入由 `u8 % 3` 覆盖）、`crates/trit-ops/kani/proofs.rs`
   七条浮点/掩码护栏、`crates/trit-ir/kani/proofs.rs` 两条 IR 求值/常量折叠锚点；
   `--engine kani` 逐条跑并写报告；
   M4.3 已接 proptest：`crates/trit-core/tests/proptest_algebra.rs` 三个模块各六条定律，
   `--engine proptest` 按模块写三条记录；Kani required 的登记因 12 个旧 PR 没有
   `kani.yml` 被 `branch protect --apply` 拒推，待队列清空后再加。M4.4 已完成 Creusot
   评估，结论是不接必跑（[CREUSOT.md](CREUSOT.md)）。
7. **M5**（远期）：面向三值/位平面领域更强的验证器（当前不启动）。

## 7. SIMD：口径拆分

“SIMD 路径与标量路径等价”不是一个命题，而是三层，能证的程度不同：

| 层 | 位置 | 可证性 | 手段 |
|---|---|---|---|
| 寄存器内位并行（SWAR） | `trit-core/src/bulk.rs`、`bits.rs` 的 `u64` 平面 | **可证**，且已证 | Verus 整向量/逐位等价 + `tests/bridge_bits/bulk.rs` |
| 查表/掩码整数核 | `crates/trit-ops/src/simd.rs` 的 `MASK_LUT`、`crates/trit-ops/src/pack.rs` 的 `pack_row` / `Rail::from_planes` / `Rail::from_trits` / `Rail::to_trits` / `Rail::dot` / `Rail::dot_scalar` / `Trytes` 编解码、`crates/trit-core/src/f3.rs` 的 `sum_mod3` / `dot_mod3` | **可证**（整数语义）；上述构造已模型层形式化 | `pack_row` 见 `Spec/PackRowSpec.lean` / `PackRowRefines.lean`（`packRow_refines`）；`MASK_LUT` 见 `Spec/MaskLutSpec.lean` / `MaskLutRefines.lean`（`maskLut_refines`）；`Rail::from_planes` 见 `Spec/RailSpec.lean` / `RailRefines.lean`（`fromPlanes_refines`）；`Rail::from_trits` / `to_trits` 见 `Spec/RailBitsSpec.lean` / `RailBitsRefines.lean`（`railBits_refines`）；`Rail::dot` / `dot_scalar` 见 `Spec/RailDotSpec.lean` / `RailDotRefines.lean`（`railDot_refines`）；`Trytes` 见 `Spec/TrytesSpec.lean` / `TrytesRefines.lean`（`trytes_refines`）；`sum_mod3` / `dot_mod3` 见 `Spec/F3Mod3Spec.lean` / `F3Mod3Refines.lean`（`f3Mod3_refines`）；其余 `mask2_matches_single_bitwise` 等差分为代码级覆盖 |
| 浮点 AVX2 内核 | `trit-ops/src/simd.rs` 的 `row_dot_mask`、FMA / F16C 路径 | **不可用 Verus/Lean 证**：无 IEEE-754 模型、FMA 舍入不可交换 | **Kani 0.68 部分覆盖**：`crates/trit-ops/kani/proofs.rs` 证明 `MASK_LUT` 全 256×8 表、`hsum` 归约顺序、空/零掩码、短行 `row_dot_f32` 尾路径（n<32）与 NaN/Inf/极值、`quantize_act_q8` 输入校验；非空掩码的 `row_dot_mask` 与 FMA/F16C 整函数因 Kani 0.68 未建模 `simd_fma`/`simd_cast`、且 CBMC 报 `simd_sub` 溢出检查错误而不可证。真机位精确护栏见 `crates/trit-ops/src/simd/tests_precision.rs`（掩码空间带权穷举 3^8、两行版同空间穷举、f32/f16 边界长度与 NaN/Inf/subnormal/MAX、q4 块边界与特殊 scale）与 `crates/trit-ops/src/simd/tests_f16.rs`（f16 全 65,536 bit pattern 穷举转换/向量路径 + 固定种子随机位模式差分） |

**SIMD Kani 现状（Kani 0.69.0 / CBMC 6.11.0；2026-12-27 升到 0.69.0 后 CI 实测同一组 12 条仍全过，下面逐条读数为 0.68.0 / 2026-12-24 实测）**

- 能闭合（`python3 scripts/verify.py --engine kani` 逐条跑，共 12 条：trit-core 3 条 +
  trit-ops 7 条 + trit-ir 2 条）：`mask_lut_matches_bits`（符号 `b: u8, k < 8` 覆盖整张 256×8 表）、
  `hsum_concrete_lane_order`、`row_dot_mask_empty_and_zero`、
  `row_dot_f32_tail_lengths`（0/1/7/15/16/17/31 与标量逐位一致）、
  `row_dot_f32_special_tail`（NaN / ±Inf / MAX / MIN_POSITIVE / subnormal / Inf×0）、
  `quantize_rejects_nonfinite_all_bits`（全部非有限 `u32` 位模式）、
  `quantize_rejects_unaligned`。
- 不能闭合：Kani 0.68 对 `_mm256_fmadd_ps`（`simd_fma`）与 `_mm256_cvtph_ps`
  （`simd_cast`）直接报 unsupported，因此 `row_dot_f32` 进入 32 元素 FMA 块后、
  以及 `row_dot_f16` / `row_dot_q4` 的整函数都无法验证；`row_dot_mask` 的非空掩码
  查表会把任意位模式带入 `_mm256_sub_ps`，CBMC 的浮点溢出检查报
  `attempt to compute simd_sub which would overflow`（`--no-overflow-checks` 只关普通
  检查，关不掉这个 intrinsic 检查）。这些路径由下面的真机位精确护栏兜底，不能写成
  定理。
- 位精确护栏（`tests_precision.rs`，均要求 `f32::to_bits()` 相等或按 NaN/±Inf
  分类断言）：`mask_exhaustive_byte_weighted_bitwise` 用 `x[k] = 2^k` 穷举全部
  3^8 互斥字节并在非活跃 56 车道塞 NaN/±Inf/MAX/subnormal；
  `mask2_exhaustive_byte_bitwise` 对两行同时穷举 3^8；`mask_two_words_high_low_exact`
  覆盖多字行 `base = b * 64`；`f32_prefix_lengths_bitwise_exact` 扫 n=0..129；
  `f16_prefix_lengths_bitwise_exact` 扫 n=0..65；`q4_block_boundaries_bitwise_exact`
  覆盖 0..4 块、非 18 字节倍数尾部与空行；另有 f32/f16/q4 特殊值分类护栏。
  `tests_f16.rs` 穷举全部 65,536 个 binary16 位模式：F16C 单值转换与标量解码逐位一致
  （NaN 同判）、每个位模式轮流进 16 车道向量覆盖 `_mm256_cvtph_ps`/FMA/横向求和，
  并用固定种子 SplitMix64 做 512 组随机位模式行点积差分；`avx2()` 运行时检测补上 F16C。
- 护栏顺带修出标量回退的符号位分叉：`scalar::row_dot_f32` / `row_dot_f16` 原先用
  `.sum()`，空行返回 `-0.0`，而 AVX2 `hsum(+0)` 返回 `+0.0`；现在显式从 `+0.0`
  累加（标量实现拆到 `crates/trit-ops/src/simd/scalar.rs`，同时腾出 `simd.rs` 模块预算）。

结论：能把“SIMD = 标量”证成定理的是第一层；第二层里 `pack_row`、`MASK_LUT`、
`Rail::from_planes`、`Rail::from_trits` / `to_trits`、`Rail::dot` / `dot_scalar`、`Trytes` 编解码与 `trit-core::f3` 的 `sum_mod3` / `dot_mod3` 已有模型层 refinement，其余查表核与浮点内核仍待形式化或
走 Kani/差分；第三层（浮点内核）即使输入取 `±1` 做了全掩码穷举，也只是**差分
证据**，不是定理。当前 Kani 只覆盖非 FMA/F16C 的边界与查表顺序，其余由真机
位精确护栏承担；`trit-simd` 的 popcount 派发
（AVX512/POPCNT/NEON/Scalar）属于“同一整数结果、不同速度”，
可用 `popcount` 的位级定义 + 后端间差分覆盖。


