### Changed（第十二批模块预算债务拆分）

- `lean/TritFormal/WSPPlanSearch.lean` 871 → 789 行，只保留激活约束装配、
  输出层逐行求解、隐藏候选回推与 `plan_edits` 包装。
- 新增 `lean/TritFormal/WSPPlanSearchTypes.lean`（121 行）：承载
  `PlanOptions` / `defaultPlanOptions`、`PlanFailureReason`、`OutputSolve`、
  `SearchOutcome`、`PlanFailureModel` 与 `DetailedOutcome`，并补节点投影与
  构造子互斥的三件套锚点。
- `lean/TritFormal.lean` 显式导入新模块，回收一处文档空行保持 919 行。
- module budget 债务 19 → 18；非 Rust 职责面债务保持 18；
  `lake build TritFormal.WSPPlanSearch` 与证明三件套门通过。
