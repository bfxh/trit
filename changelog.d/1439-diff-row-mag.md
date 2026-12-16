### Added（`lean`：行级编辑的幅度语义 `WSPDiffExactRow`）

- 新模块 `lean/TritFormal/WSPDiffExactRow.lean`：`stepMag` / `runMag` 给出 `swapRows` / `negateRow` 对 `bias_f32` 的真实动作（换位 / 翻符号），`setBias` 仍清空整层，其余逐点编辑不动。
- `runMag_ne_nil`（补丁里没有 `setBias`、起始幅度非空 ⇒ 跑完仍非空）与 `runMag_nil_imp_mem_setBias`（起始非空、跑完为空 ⇒ 补丁里必有 `setBias`）合起来说明 `[]` 只能由 `setBias` 造出来，这是 `reconcile` 首档“目标为空、源不为空 ⇒ 必须清空”的模型依据。
- 四条并排示例钉住投影边界：`[3]` 经 `negateRow` 到 `[-3]`、`[1,2]` 经 `swapRows` 到 `[2,1]`，而 `DiffExact.runF32` 对同一输入报原值，即 `Pointwise` 前提确有必要。
- 修正模块头里“`List.set` 越界补零”的错误说法：Lean 越界是原样返回，因此非空结论需要显式前提 `l ≠ []`，这也与 `net.rs::swap_rows` 的空幅度早退一致。

### Gates

- `lake build` 322 jobs 通过；`scripts/lean_axioms.py` 167 文件、0 sorry / 0 axiom、`native_decide` 22/22；`scripts/lean_scope.py --verify` 29/29 + 7/7。
