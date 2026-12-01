# 任务：TriVec bulk 语义桥（Lean 模型 ↔ Rust/Verus 打包层）

> 级别 **S+**；这是真实任务卡，不是模板。判断对象是「Lean 语义模型与 Rust
> `TriVec` 打包层之间的细化接口」，不是「再证一条显然的交换律」。
> 起点：`origin/main` 的 `337fb667`；执行前以实际 tip 复核。

## 元数据
- task_id: trivec-bulk-bridge
- level: S+
- role: formal
- start_sha: 337fb667
- oracle: lean
- formal_scope: TriVec 语义模型（无限位平面）到 u64 打包层的细化接口；长度 0..130，跨字边界
- reproduction_gap: Rust 的 u64 打包/掩码/padding 不能由 Lean 无限位平面模型直接复现；Lean 只证语义层，打包层由 Verus 锚点与 bridge_bulk.rs 覆盖；定理 ≠ 实现正确性

## 级别与当量
S+；约 3–5 天；可拆成 Lean 语义、Rust 数据桥、Verus 打包层三条并行子线。

## 起点
- 仓库：`bfxh/trit`
- 分支：`feat/trivec-bulk-bridge`
- 起点 SHA：`337fb667`
- 环境：Lean `4.35.0`（`interop/lean/lean-toolchain` 固定）；Rust 1.89+；Verus 按 `verus/` 现有工具链。

## 必读（按顺序）
- `interop/lean/Trit/Bulk.lean`：现有 `TVec` 语义模型与 35 条定理。
- `crates/trit-core/src/bulk.rs`：Rust `TriVec` 的位平面、`from_ternary` / `try_get` / `try_set`。
- `verus/src/bulk.rs`、`verus/tests/bridge_bulk.rs`：u64 打包层的现有锚点与对拍。
- `docs/specs/FRONTIER.md` §3：负结果与「定理 ≠ 实现」的边界。

## 目标
### G1 Lean 侧数据桥
`interop/lean/Main.lean` 输出 `TriVec` 的 bulk 向量（至少覆盖长度 0 / 1 / 63 / 64 / 65 / 130），
字段与 `interop/runner` 的 JSONL 契约一致；不得改变现有 738 条 K3/Belnap4/Pack5 输出。

### G2 Rust 侧对拍
新增 `interop/vectors/bulk.json` 与 runner 分支，逐条比较 Lean `view` 与 Rust `TriVec::get`；
`Unknown` 不得折叠成 `False`；缺项、多项、值不一致都判红。

### G3 形式化接口
在 `Trit/Bulk.lean` 增加并证明 `bulkBridge_view`：对合法 `TVec`，数据桥读出的第 `i` 位
等于 `view`；若只能做到有限长度，必须写明覆盖域，不得用 4 位穷举冒充 0..130。

### G4 细化缺口
把「Lean 语义层已证 / Verus 打包层已证 / 仍 assumed」三类逐条写进
`docs/specs/TRIVEC-REFINEMENT.md`；每一条 assumed 必须给出反例搜索或为什么不可判定。

## 非目标
- 不用 Lean 定理直接声称 Rust `TriVec` 实现正确；不把数据级桥说成 runtime FFI。
- 不实现跨进程容器 v0.2、Belnap 5/9 值、SAT/BDD/ATPG。
- 不放宽 `wf`（两个位平面互斥）或把 `(1,1)` 非法状态合法化。

## 形式化 / 独立 oracle
- 主定理: `TritFormal.Bulk.fromTernary_view`（现有语义锚点）；新增 `TritFormal.Bulk.bulkBridge_view`（数据桥往返）
- 覆盖域: 长度 0..130 的 TriVec，跨 u64 字边界；随机 10k + 边界 0/1/63/64/65/130
- 第二 oracle: Rust `trit-core` 的 `TriVec` 与 `interop/runner` 对同一 `bulk.json` 逐条比对；SAT 只用于有限位模式
- 反例搜索: 随机 10k 对 + 边界长度 + `(1,1)` 非法位对 + 越界索引
- 复现缺口: u64 打包/掩码/padding 不在 Lean 模型中；Lean 定理只到语义层，不能声称 Rust 实现正确

## 验收
```bash
cd interop/lean && lake build
cd interop/lean && lake exe tritLean | tee "${TMPDIR:-/tmp}/lean-vectors.jsonl"
cargo test -p trit-core --lib bulk --locked
python -I scripts/task_card_lint.py --root .
python -I scripts/module_budget.py
```
期望：Lake build rc 0 且无 `sorry`；`bulk.json` 的 Lean/Rust 逐条 DIFF 0；`trit-core` bulk 测试全过；
任务卡 lint 与 module budget rc 0；负结果与 assumed 项已入 `docs/specs/TRIVEC-REFINEMENT.md`。

## 禁区
- 不推 `main`；不抬 `module_budget` 台账上限；不改判据含义或测试期望。
- 不用 `sorry` / `axiom` / `native_decide` / `unsafe` 过门。
- 不把 Lean 定理写成「Rust 内核已正确」；两者必须分开。
- 不新增 `docs/AGENT-TASKS/` 文件（公开树 privacy 门禁不允许）；任务卡放 `docs/specs/`。

## 失败模式与回退
- 数据桥契约对不上 → 先写最小 5 条向量钉字段名与顺序，不猜。
- 只能证明有限长度 → 写明 `w=0..130` 覆盖域，并把它列为未证的一般化。
- Rust/Verus 打包层无法细化 → Lean-only，写明缺口与 `bridge_bulk.rs` 现有覆盖，不升格为实现正确性。
- 负结果 → 入 `docs/specs/TRIVEC-REFINEMENT.md` + `CHANGELOG.md`，带复算命令。

## 交付物
- Lean 模块 / 数据桥 / Rust 对拍 / Verus 缺口说明四处同步。
- `interop/vectors/bulk.json`、`docs/specs/TRIVEC-REFINEMENT.md`、`task-evidence.json` 证据包。
- PR 描述含测试数、`#print axioms`、DIFF 计数、benchmark（若有）与负结果。

## 自检清单
- [ ] S+ 七门槛逐条有证据
- [ ] `routing` 回执由 `model_router.py --task-card` 生成，role/task_id/card sha 与卡一致
- [ ] `python scripts/task_card_lint.py --root .` 通过
- [ ] `python tools/task_evidence.py --all --root .` 通过
- [ ] `cargo test -p trit-policy --test frontier_design` 通过
- [ ] 一个任务包一个 PR，可独立回滚
