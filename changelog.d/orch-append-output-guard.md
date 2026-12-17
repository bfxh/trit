### Fixed（trit-orch 追加写盘统一走原子 `append_synced`，堵住 OpenOptions TOCTOU）

- 新增 `io_append::append_synced`：先由 `trit_fsguard::reject_output` 拒绝符号链接/硬链接/特殊文件，读取旧内容后拼新内容写唯一临时文件并 `sync_data` 原子替换，返回旧内容供回滚；不再在 `reject` 后裸 `OpenOptions::append` 打开目标。
- `TraceEventStore::append_batch`、`TraceStore::append`（影子轨迹）、`tritdb-cas` 压缩记录 `record_compacted` 均改走 `append_synced`；sidecar/锚点失败的回滚改为原子重写旧内容，不再依赖已打开句柄 `set_len`。
- 新增 `crates/trit-orch/tests/output_append_hardlink.rs`（trace 与 shadow 真实硬链接拒绝），新增 2 条 mutation 均 caught；`module_budget_baseline.json` 收紧 `shadow/store.rs`、`trace_store/write.rs`、`trace_store/commit.rs`、`tritdb_backend/cas_compact.rs` 并登记新文件。
