### Added（wspace：`plan::lift` 的 Lean 部分模型与 Rust↔Lean 向量对拍）

- 新增 `lean/TritFormal/WSPPlanLift.lean`：建模 `makeStep`（行号界检查 + `buildChecks` + `verifyRowChecks`），证明 `makeStep_some_sound` 与 `makeStep_checks_length`；建模 `finishPlan` / `planEditsResult`，证明 `finishPlan_solved_verify` 与 `planEditsResult_verify`（成功结果必过独立 `verifyPlan` 复核门）；建模 `outputConstraints` 并证明 `outputConstraints_hit`（约束逐条命中 ⇒ 样本在该行输出等于 oracle 值）。
- `lean_vectors` 新增 `lift` 段：真跑 `plan_edits_detailed` / `verify_plan` / `plan_edits` 生成 4 个成功用例（单层输出行编辑、空改动精确命中、两层输出层编辑、隐藏层回推）与 1 个输出行无解失败用例；从成功计划的每一步提取 `makeStep` 对拍用例，真跑失败诊断并断言 `RowInfeasible { layer: 0, row: 0, max_changes: 1 }`。
- `WspVectors.lean` 新增 `PlanLift` 段与 `lift_solved_agree` / `lift_step_agree` / `lift_row_infeasible_agree`，由 Lean 逐例 `decide`；`wsp_lean_align.py --write` 重新生成后核对通过，`TritFormal.WspVectors` 构建通过。
- `.github/lean-pending.txt`：`plan/lift.rs` 仍留在 pending（诚实部分模型），文件头与注释列明未建模边界：`search_plan` 隐藏候选排序、递归回推、`nodes` / `max_total_nodes` 预算路径与 `solve_row` 搜索状态机、失败原因分类；`plan/{candidates,types}.rs` 继续留在 pending。
- `module_budget_baseline.json` 登记新文件 `examples/lean_vectors/lift.rs`；`plan.rs` 行数压缩回既有棘轮上限内；`scripts/god_object_surface.json` 登记新结构体 `LiftSolvedCase` / `LiftStepCase` / `LiftRowInfeasibleCase`。
