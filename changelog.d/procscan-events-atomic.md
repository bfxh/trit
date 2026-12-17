### Fixed（`trit-procscan --events` 输出改走 fsguard 原子写）

- `trit-procscan run --events` 的事件 JSONL 不再直接 `fs::write` 到用户路径（此前没有输出守卫，预置硬链接会截断包外文件，符号链接也会被跟随）；抽到 `src/output.rs` 统一调用 `trit_fsguard::save::write`，拒绝链接/非普通文件并原子替换。
- 新增 `output::tests::hardlink_events_output_is_rejected_and_victim_untouched` 硬链接写穿测试与对应 mutation；`output_write_baseline.json` 收紧 1 个写点，`module_budget_baseline.json` 收紧 `main.rs` 并登记 `output.rs`。
