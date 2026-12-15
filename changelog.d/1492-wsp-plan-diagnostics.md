### Fixed（wspace：残差层不可达目标的约束编码）

- `plan::row`：修正残差层 `target_clauses` 对“跳连值与目标组合不可达”的编码。当 `skip = Neg` 且目标为 `Pos`（或 `skip = Pos` 且目标为 `Neg`）时，不再给出会返回错误解的单一不等式，而是给出一对矛盾约束使求解器正确返回 `Infeasible`。

### Added（wspace：编辑计划失败诊断与小网穷举对拍）

- `plan`：新增 `plan_edits_detailed` 与 `PlanOutcome` / `PlanFailure` / `PlanFailureReason`，区分空网、行在 `max_changes` 内无解、行节点预算耗尽、总预算耗尽、无隐藏候选、隐藏候选耗尽与复核失败，并携带节点数和失配样本数；`plan_edits` 保持原签名不变。
- 新增集成测试 `tests/plan_diagnostics.rs`：小网穷举对拍普通层 / 残差层 `solve_row` 与单层 `plan_edits`，随机两层网验证成功计划必可复核且失败诊断一致，并显式覆盖各失败分类。
- 拆分公共类型到 `plan/types.rs`、隐藏候选生成到 `plan/candidates.rs`，保持模块行数预算。
