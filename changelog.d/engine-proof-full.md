### 引擎证明全覆盖：30 项矩阵、全部 Rust 锚点与 `trit-machines` 收口

引擎语义安全包从 22 项扩到 30 项覆盖、0 pending：

- 清空 `.github/lean-pending.txt` 中 `trit-machines` 的 11 条未证路径，新增
  `TritFormal.MachinesRefines`（vm 直线程序、CA 规则/步进、graded 投票、SNN
  阈值与分母），并把 `ca` / `graded` / `snn` / `vm` 纳入 `.github/lean-scope.txt`；
  汇编器/CLI 胶水按 `scripts/lean_lib_baseline.json` 的 waiver 保留。
- 为覆盖矩阵的 17 个仅有 Lean 模型的条目补上 `rust_anchors`：新增
  `crates/trit-core|trit-ops|trit-eval|trit-machines/tests/lean_model_anchor.rs`
  与 `crates/trit-ops/src/simd.rs` 内的代码级断言，并给
  `crates/trit-ir/tests/ir_code_anchor.rs` 补流水线编排与枚举锚点。
- 新增 `AssignmentMetaSpec` / `SimplifyDerivedSpec` / `IrRoundtripSpec` 三组
  纯规格与 refinement 证明（含 `Ir::to_expr` 往返与 `eval_matrix` 对拍），
  以及 `CheckerAnchorSpec` / `EmitSpec` / `SpecCheckerSpec` 三组检查器契约；
  `IrCert` / `ProveCert` / `ModNCert` 与 `trit-ir::{cert,emit,spec}` 检查器
  正式登记进矩阵，全部 30 项都有 `rust_anchors`。
- 把 `crates/trit-ir/src/{emit,spec}.rs` / `spec/**` 纳入 `.github/lean-scope.txt` 并收紧模块基线；
- 更新覆盖矩阵基线、`docs/engineering/ENGINE-PROOF-MATRIX.md` 与
  `LEAN.md` / `VERIFICATION.md` 口径；规格变异扩到 53 条，公理审计
  `TARGETS` 扩到 28 个证明模块。
