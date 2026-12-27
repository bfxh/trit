### Fixed（wspace：第二十三轮红队 R94–R98 差分重要性溢出、残差层移植拒绝、rebase `bias_f32` 分类与 MCP 工件状态校验）

- 新增 `delta/importance.rs`：`diff_weights` 改用 f64 计算权重 / 偏置差分幅度并删除非有限跳过，修复有限极值（如 `+2e38` 与 `-2e38`）在 f32 中差分溢出成 `inf` 后被静默丢弃、`changed_trits` / `changed_bias` 少报的问题（R94）。
- `transplant_units` 拒绝源或目标为残差跳连层的移植，返回 `Error::Wire`，不再静默产出破坏残差语义的补丁（R95）。
- 新增 `rebase/classify/rows.rs`：`row_eq`、`row_eq_negated`、`row_fingerprint` 纳入 `bias_f32` 位模式；`SetBias` 按完整 touched state（含整层 `bias_f32` 清空）分类，修复 `SwapRows` / `NegateRow` / `SetBias` 的 false `Clean`、false `AlreadyApplied` 与漏报冲突（R96）。
- `mcp/verify.rs` 的往返、状态变化、回滚检查及 `before_state` / `after_state` 统一改用完整 `codec::checksum`，仅改 `scale` / `bias_f32` 的补丁不再被判 `state_changed=false` 或绕过往返检查（R97）。
- `wire::net_summary` 的 `state` 改为完整工件校验和并新增 `behavior_state` 保留行为哈希；`check_expect` 改用 `checksum`，与 `wsp_read` 的 `summary.state` 同口径，仅改 `scale` / `bias_f32` 的过期工件会被 `state_mismatch` 拒绝（R98）。
- 新增 `tests/redteam_round23.rs`（R94–R98），红队测试 96 → 101；`scripts/mutants/trit-wspace.json` 476 → 485 条（新增 9 条逐条 caught）；`module_budget_baseline.json` 登记 `delta/importance.rs`、`rebase/classify/rows.rs`、`tests/redteam_round23.rs` 并收紧 `delta.rs` / `transplant.rs` / `rebase/classify.rs`，`tests/wire.rs` 同步 `state` 断言，文档同步。
