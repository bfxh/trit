### Fixed（wspace：第三十一轮红队 R131–R134 修补作用域行号溢出、低秩残差输入契约与 TIES 裁剪参数）

- `repair::scoped_candidates` 在 `row_ops=true` 的公开 `RepairOptions.scope` 路径上用 `checked_add(1)` 判断相邻行，`row = usize::MAX` 的 `SetTrit` 不再在 debug 构建中因 `row + 1` 溢出 panic，由后续编辑应用返回 `Error::OutOfBounds`（R131）。
- `LowRankResidual::build` 在构造残差前检查 `weight` 每个元素有限，非有限值返回含“非有限值”的 `Error::Wire`，避免生成全 NaN 侧车（R132）。
- `LowRankResidual::build` 在构造前检查 `scales` 每个值有限且为正，零/负数/非有限值返回 `Error::InvalidScale`（含行号），与 GPTQ 量化入口口径一致（R133）。
- `merge_tasks_weighted_trim_report` 经 `trim_check::validate` 校验 `TrimOptions.margin` 与 `TrimTop::Fraction`：非有限或负数返回含字段名的 `Error::Wire`，不再把 `Fraction(NaN/负)` 静默夹成 1 票或让 `margin(NaN)` 退化为不裁剪（R134）。
- 新增 `tests/redteam_round31.rs`（R131–R134），红队测试 133 → 137（target 138 → 142）；`scripts/mutants/trit-wspace.json` 535 → 540 条（新增 5 条逐条 caught）。`residual/input.rs`、`task_merge/trim/trim_check.rs`、`tests/redteam_round31.rs` 由 `module_budget.py --update` 登记；本轮无 Lean 模型/向量改动，上述路径均不在 `.github/lean-scope.txt`。
