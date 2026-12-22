### 引擎语义安全包补齐 simplify：8 项覆盖、0 pending

- 新增纯规格 `lean/TritFormal/Spec/SimplifySpec.lean`（`SimplifyOptions` / `SemEq` / `SimplifyRefines`）与证明 `lean/TritFormal/SimplifyRefines.lean`：模型化 `trit-eval` 化简器的递归结构重写（双否定、常量折叠、单位元、幂等、吸收、毒值语义、交换律规范化、Kleene 蕴含展开）与语义常量检测，证明 `evalExpr_rewrite` 语义保持、`exprSize_rewrite` 树不增，并收束主定理 `simplifyWith_refines` / `irSimplify_refines`；反例 `bochvar_no_absorption`。
- 规格反向变异扩到 12 条（新增 `simplify-spec-size-implies-true`、`simplify-proof-wrong-implies-k3`）；公理审计扩到 9 个证明模块（`SimplifyRefines` 仅继承 `Classical.choice`）。
- 覆盖矩阵新增 `trit-eval::simplify` 与 `trit-ir::passes::Simplify` 两个覆盖项，`required_source_paths` 纳入 `crates/trit-eval/src/simplify.rs`，`pending` 清零；矩阵基线、证明覆盖矩阵文档与 `VERIFICATION.md` 同步更新。
