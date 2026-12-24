### 补齐 TriVec 查询/相等接口的 Lean 形式证明与引擎证明矩阵条目

- 新增 `lean/TritFormal/Spec/BulkQuerySpec.lean` 与 `lean/TritFormal/BulkQueryRefines.lean`，在规范化前提 `Canonical` 下给出 `to_bools` / `count_unknowns` / `PartialEq` 的端到端 refinement：`to_bools` 的 `some` 条件与逐位取值、未知计数等于有效位未知数、`heapEq` 与按值相等语义等价（不受 `unknowns = none` 与全零 `some` 表示差异影响）。
- 在 `scripts/lean_engine_matrix.json` 增加 `tri-vec-query-api` 覆盖项（17 项覆盖、0 pending），同步规格清单、规格反向变异（4 条）、公理审计目标与棘轮基线；更新 `docs/engineering/ENGINE-PROOF-MATRIX.md`、`LEAN.md`、`VERIFICATION.md` 与 `docs/README.md`。
