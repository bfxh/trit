### Added（wspace：`plan::row` 的 Lean 模型与 Rust↔Lean 向量对拍）

- 新增 `lean/TritFormal/WSPPlanRow.lean`：建模 `targetClauses` / `clausesHold` / `rowResult` 并证明 `targetClauses_iff`（普通层与残差层 9 种 `(skip, target)` 组合下约束成立 ⇔ 行最终输出等于目标）；建模 `maxGain` 并证明 `maxGain_ge_gain`（系数为 `±1/0` 时单变量贡献增量不超过该界）；提供穷举参照 `feasibleWithin` / `minimalChanges` 与小网性质 `feasibleWithin_empty`。
- `lean_vectors` 新增 `row` 段：真跑 `row_preactivation` / `row_output` / `verify_row_checks` 生成 4 个探针用例（普通层、残差跳连、篡改 preactivation、错误目标），并真跑 `solve_row` 生成 7 个求解用例（权重翻转、无解冲突、零改动、仅偏置、残差零输出、残差不可达目标、空约束），覆盖 Solved / Infeasible 分类与最小改动数。
- `WspVectors.lean` 新增 `PlanRow` 段与 `row_probe_agree` / `row_solve_agree`，由 Lean 对同一组向量逐例 `decide`；`wsp_lean_align.py --write` 重新生成后核对通过。
- `.github/lean-scope.txt` / `lean-pending.txt`：`plan/row.rs` 进入证明域，`plan/{candidates,lift,types}.rs` 继续留在 pending；模型不逐行复刻 `search` 的 `seen` 去重、分支排序、`nodes` 计数与 `BudgetExhausted` 节点数，只在文档中注明边界。
- `module_budget_baseline.json` 登记新文件 `examples/lean_vectors/row.rs`；`plan.rs` 行数压缩回既有棘轮上限内。
