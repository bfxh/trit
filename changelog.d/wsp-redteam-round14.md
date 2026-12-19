### Fixed（wspace：第十四轮红队 R55–R58 WSPM 条目表下界、safetensors 重名与日志验证集存储）

- `wspm::unpack` 的区间校验新增条目表末尾下界，拒绝 blob 偏移指向 header / 条目表内的嵌入字节（R55）。
- `safetensors::write_tensors` 在写出前拒绝重名张量，避免 header map 覆盖先前条目而数据区保留两份权重；`export-safetensors-dir` 跳过已被其他条目作为 bias 引用的独立张量条目，不再生成重复的 bias 张量（R56）。
- 新增 `audit/limits.rs::check_logged_oracle`，`AuditLog::from_jsonl` 与 `parse_shard` 解析验证集时统一核对 `MAX_LOGGED_ORACLE` 上限（R57）。
- `LogEntry.oracle` 改为 `Option<Arc<Value>>`，日志 `oracle_ref` 与分片同片 `oracle_index` 引用共享同一份验证集存储，避免逐条深拷贝整份 JSON（R58）。
- 新增 `tests/redteam_round14.rs`（R55–R58），`docs/security/WSP-REDTEAM-STACK.md` 更新为 61 条，`WSP-HANDOFF.md` 同步。
