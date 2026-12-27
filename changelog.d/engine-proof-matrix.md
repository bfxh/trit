### 引擎语义安全包：TriVec 面上证明与覆盖矩阵

- `TriVec::or_assign` / `TriVec::not` 新增纯规格 `Spec/BulkOrSpec.lean` / `Spec/BulkNotSpec.lean` 与端到端 refinement 证明 `BulkOrRefines.lean` / `BulkNotRefines.lean`（`orAssign_refines` / `not_refines`），复用已有堆层引理，不枚举长度/位模式。
- `trit-eval` 位并行求值新增 `Spec/EvalSpec.lean` + `EvalRefines.lean`：逐 lane `TriBit` 与标量 `IrCert.evalOp` 对齐推广到任意表达式树、任意赋值与三套代数（`evalBit_refines`）。
- `trit-ir` 常量折叠与 CSE 新增 `Spec/IrPassSpec.lean` + `IrPassRefines.lean`：把 `IrFold` / `IrCse` 收束为 `FoldRefines`（含树大小不增 `fold_size_le`）与 `CseRefines`。
- 规格反向变异扩到 10 条并覆盖全部 5 个纯规格；公理审计扩到 8 个证明模块；WSP 三文件仍严格 choice-free，`Bulk*Refines` / `EvalRefines` / `IrPassRefines` 仅允许继承的 `Classical.choice`。
- 新增 `scripts/lean_engine_matrix.py` 证明覆盖矩阵与反向棘轮门禁（6 个覆盖项、2 个 pending），文档 `docs/engineering/ENGINE-PROOF-MATRIX.md`，接入 `lean.yml`；自测 14 项、变异 6/6。
