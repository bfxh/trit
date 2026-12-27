### Fixed（wspace：第二十四轮红队 R99–R103 analyze 组合预算、DARE scale 差分与层丢弃顺序、单位 λ 长度、trim 空票 panic）

- 新增 `analyze/budget.rs`：`analyze_pairs` / `analyze_triples` 的预算按坐标分组统计合法组合，扣除同坐标候选互斥对；1×1 网络 4 个合法点对、2×1 网络 32 个合法三元组不再被按原始 `C(C-1)/2` / `C(C-1)(C-2)/6` 误判超限（R99）。
- 新增 `dare/plan.rs`：`rate = 0` 直接返回 `Patch::diff` 完整差分（`kept` 排除 `SetScale`）；`rate > 0` 保留无保留差分行的 tuned scale（不重标度），层 DARE 先判 `keep` 再决定逐行重标度，避免整层本应丢弃却因重标度溢出报错（R100）。
- 新增 `scale/expected.rs`：`scale_task_units` 在遍历后按 `Layer` / `Row` / `Block` 精确校验 `lambdas.len()`，空 `TaskVector` 也会拒绝缺省或多余的 λ，返回 `Shape { what: "unit_lambdas" }`（R101）。
- `TrimOptions::keep` 在 `available = 0` 时直接返回 0，修复 `TrimTop::Fraction` 的 `clamp(1, 0)` panic（R102）。
- `task_merge` 的加权投票在 `trim_and_sum` 把票集裁空（如 `TrimTop::Count(0)`）时按丢弃坐标处理，不再索引 `targets[0]` panic（R103）。
- 新增 `tests/redteam_round24.rs`（R99–R103），红队测试 101 → 106；`scripts/mutants/trit-wspace.json` 485 → 493 条（新增 8 条逐条 caught），更新 `wspace-dare-layer: 整层跳过` 锚点；`tests/redteam_round21.rs` 的 r86 增补 `rate > 0` 残差拓扑拒绝断言，避免 `rate = 0` 快捷路径掩盖 DARE 自身拓扑检查的旧变异。`module_budget_baseline.json` 登记 `analyze/budget.rs`、`dare/plan.rs`、`scale/expected.rs`、`tests/redteam_round24.rs` 并收紧 `analyze.rs` / `dare.rs`，文档同步。
