### Fixed（wspace：第十六轮红队 R63–R66 验证集预检、检查点 oracle 上限、分片单表上限与成本溢出）

- `audit/limits/preflight.rs` 在构造 `Oracle` 前按 JSON 声明估算样本数（显式数组长度或 domain `base^vars`），超过 `MAX_LOGGED_ORACLE` 提前拒绝；`wire::oracle_from_value` 先 `chars().count()` 校验长度再收集表字符（R63）。
- `checkpoint_from_value` 移到 `wire/compose/checkpoint.rs`，拒绝非数组 `oracles`，先检 `MAX_SHARD_ORACLES` 项数上限并逐项调用 `check_logged_oracle`，通过后才克隆（R64）。
- `ShardedLog::into_shards` 拆到 `shard/into.rs`，检查单分片 `inherited + local <= MAX_SHARD_ORACLES`，不再产出自身无法解析的分片（R65）。
- `Patch::cost` 的所有计数与 `touched` 改饱和累加，超大 `FillTile` / `SetTile` 不再在 `Program::run` 计算成本时溢出 panic 或回绕（R66）。
- 新增 `tests/redteam_round16.rs`（R63–R66），红队测试 69 条，`docs/security/WSP-REDTEAM-STACK.md` 与 `WSP-HANDOFF.md` 同步。
