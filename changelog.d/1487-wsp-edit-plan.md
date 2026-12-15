### Added（wspace：证明携带的编辑计划 `plan`）

- `plan::gauge`：新增 `SignedPerm` / `GaugeAlignment` / `align_gauge`，对隐藏单元行置换与行取反做 gauge 对齐；残差层强制 `Q_l = Q_{l-1}`，输出层固定恒等，`apply` 生成对齐后的网络，`verify` 复核逐字段相等。
- `plan::row`：新增行级 margin 约束求解器 `solve_row`，把普通层与残差层的三值输出目标化成 pre-activation 的整数线性不等式，用迭代加深 + 冲突约束分支定界求最小改动 trit 数，并给出逐样本 `RowCheck` 记录与 `verify_row_checks` 复核。
- `plan`：新增 `plan_edits` / `EditPlan` / `PlanStep` / `verify_plan`。先解输出层；输出层不可行时按候选向隐藏层逐层回推，最终编译为事务性 `Patch`；`verify_plan` 只靠整数算术复核行记录、步骤一致性与最终 oracle 行为。
- 新增集成测试 `tests/plan_edit.rs`，覆盖 gauge 对齐（含残差耦合）、行求解最小性 / 不可行 / 残差跳连语义、输出层计划、隐藏层回推计划与篡改拒绝。
