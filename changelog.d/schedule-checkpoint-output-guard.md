### Fixed（文件检查点写盘改走 fsguard，消除可预测临时文件与符号链接目录越界）

- `FileCheckpointStore::save` 不再自己拼 `.tmp-<pid>-<nanos>` 临时文件并裸 `fs::write`：改为直接经 `trit_fsguard::save::write` 原子写目标代号文件（同目录 `create_new` 唯一临时文件 + 改名覆盖），拒绝符号链接、特殊文件与硬链接目标，关闭可预测临时路径上的写穿攻击面。
- 创建任务目录改用 `trit_fsguard::dir::ensure_dir`，在落盘前拒绝符号链接祖先（Windows 含 junction），不会先沿链接在目标目录里创建任务目录。
- 新增跨平台集成测试 `crates/trit-schedule/tests/checkpoint_output_guard.rs`（Unix symlink / Windows junction）：断言保存返回 `CheckpointError::Io`、链接目标目录保持为空；同步新增 1 条变异并被测试抓住。
- `scripts/output_write_baseline.json` 收紧 1 个裸写点（109 → 108 sites）；`scripts/module_budget_baseline.json` 收紧 `checkpoint/file.rs` 至 393 行并登记新测试。