### Changed（`--max-terms` 的项数估计改为沿表达式树累加）

- `PExpr::terms_upper()` 不再按整体次数套组合公式（齐次 `C(d+v-1, v-1)`、非齐次
  `C(d+v, v)`），改为沿表达式树累加：`a+b` 相加、`a*b` 相乘、`a^n` 按平方-乘逐轮
  模拟，每一步再用同一个组合上界压住。
- 旧口径对非齐次和式虚报得离谱：`(x+y+z)^10 + 1` 实际 67 项，估成 286；
  `(x+y+z)^200 + 1` 实际 20302 项，估成 1373701。后一个会让 `--int` 直接判
  「超过 --max-terms」，用户看到的原因是假的。
- `PExpr::pairings_rec()` 提升为 `pub(crate)`，供 `terms_upper()` 复用同一套传播；
  `homogeneous_degree()`、`degree_bound()` 与 `binomial()` 随旧口径一起删除。

### Test（项数估计不再按整体次数重算）

- `terms_upper_adds_up_instead_of_repricing_by_total_degree`：`(x+y+z)^10` 是 66 项、
  加一项是 67，不是 286。
- 变异「项数估计对加法取 max 而不是相加」被 `terms_upper_estimates_expansion` 抓住。
- 手工复验：`prove --int --max-terms 100 "(x+y+z)^10+1" "(x+y+z)^10+1"` 从「预估 286 项
  超过 100」变成证成 67 项；`(x+y+z)^200+1 --max-terms 30000` 的拒绝理由从虚报的
  1373701 项变成真实的 `i128` 溢出。
