### Fixed（wspace：第二十一轮红队 R84–R88 算法层残差拓扑、DARE 重标度、合并中点与 GPTQ 输入校验）

- 新增 `net/topology.rs::Net::check_same_topology`：在 `arch()` 形状比较之外逐层比较 `is_residual()`，不一致返回 `Wire`；`merge::align`、`transplant_units`、`rebase`、`dare_drop_impl` 统一改走该入口，堵住单层/输出层残差拓扑不一致仍返回 `Ok` 的盲区（R84–R86）。
- 新增 `dare/scale.rs::rescale`：`scale * factor` 结果非有限时返回 `Error::InvalidScale`，三处重标度路径统一接线；`dare_drop*` 不再返回带 `SetScale { to: inf }` 的不可应用 `Ok` 结果（R86）。
- 新增 `merge/mid.rs::midpoint`：同号采用 `a + (b - a) * 0.5`、异号采用半值相加，避免 `(a + b) * 0.5` 在 `f32::MAX` 上溢出并保留次正规数；`merge_vote` 的 scale / `bias_f32` 与 `task_merge` 的等权 / 加权中位数统一接入（R87）。
- 新增 `gptq/check.rs`：`finite` 拒绝 NaN/±∞ 权重或 Hessian（错误包含元素位置与实际值），`scale` 要求结果有限且严格为正；`absmean`、`quantize_grouped`、`quantize_grouped_bits` 全部接入，避免返回 `inf`/`0`/`NaN` scale 的无效工件（R88）。
- 新增 `tests/redteam_round21.rs`（R84–R88），红队测试 86 → 91；`scripts/mutants/trit-wspace.json` 455 → 469 条（新增 14 条逐条 caught，原 5 条 arch / 中位数变异锚点随代码更新并继续 caught），`module_budget_baseline.json` 登记 4 个新源文件与 `tests/redteam_round21.rs` 并收紧旧文件，文档同步。
