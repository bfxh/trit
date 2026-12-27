### 引擎语义安全包纳入 IR 求值：10 项覆盖、0 pending

- 新增纯规格 `lean/TritFormal/Spec/IrEvalSpec.lean`（`evalCompiled` / `IrCompileRefines` / `IrEvalRefines`）与证明 `lean/TritFormal/IrEvalRefines.lean`：把 `IrSemantics` 的编译保语义定理收束到 `Ir::from_expr` / `Ir::eval` 的模型层 refinement，证明 `irCompile_refines` / `irEval_refines`，并加正例 `irEval_positive` 与反例 `irEval_negative`。
- 规格反向变异扩到 14 条（新增 `ir-eval-spec-size-to-lt`、`ir-eval-proof-wrong-direction`）；公理审计扩到 10 个证明模块（`IrEvalRefines` 仅继承 `Classical.choice`）。
- 覆盖矩阵新增 `trit-ir::Ir::from_expr` 与 `trit-ir::Ir::eval` 两个覆盖项，`required_source_paths` 纳入 `crates/trit-ir/src/lib.rs`，保持 0 pending；矩阵基线、证明覆盖矩阵文档与 `VERIFICATION.md` 同步更新。
