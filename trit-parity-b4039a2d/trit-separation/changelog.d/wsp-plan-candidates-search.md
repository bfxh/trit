### Added（wspace：`plan::candidates` 与 `plan::lift` 搜索控制流的 Lean 模型及向量对拍）

- 新增 `lean/TritFormal/WSPPlanCandidates.lean`：建模 `layerOutputs`、激活收集、`flipOptions` / `candidatePatterns`、语义去重、`scoreCandidate`、稳定排序与 `takeCandidates` 截断，并证明长度界、模式非当前与去重后 `nodup` 等性质；`WspVectors.lean` 的 `PlanCandidates` 段由 `examples/lean_vectors/candidates.rs` 真跑 `hidden_candidates` 生成并逐例 `decide` 对拍。
- 扩展 `lean/TritFormal/WSPPlanRow.lean`：补齐 `RowSolveOptions` / `RowSolution` / `RowSolveOutcome` 与节点预算协议 `visitNode` / `runVisitNodes` / `RowSolverContract`，证明节点计数界与空约束返回原行。
- 新增 `lean/TritFormal/WSPPlanSearch.lean`：建模 `PlanOptions`、`PlanFailureReason`、输出层逐行求解、隐藏候选回推、节点预算与失败分类，证明 `searchPlan_nodes_le`、`planEditsDetailedModel_solved_verify` 等；`examples/lean_vectors/search.rs` 用脚本化行求解器真跑 `plan_edits_detailed` 生成成功计划、无解、行预算耗尽、总预算耗尽与候选耗尽等用例，`WspVectors.lean` 新增 `PlanSearch` 段逐例 `decide` 对拍。
- `.github/lean-scope.txt` 将 `plan/lift.rs`、`plan/candidates.rs` 与向量探针 `plan/lean_probe.rs` 纳入证明域；`.github/lean-pending.txt` 仅保留 `plan/types.rs` 等未建模面，并更新部分模型边界说明。
- 新增 `crates/trit-wspace/src/plan/lean_probe.rs` 承载隐藏候选探针；`module_budget_baseline.json` 登记新文件并保持 `plan.rs` / `plan/mod.rs` 在既有棘轮上限内。
