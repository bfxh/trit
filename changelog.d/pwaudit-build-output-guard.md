### Fixed（pwaudit 台账与 trit-build `--verify-c` 驱动写盘统一走 fsguard）

- `pwaudit --out` 台账改为先在内存生成完整 JSONL，再经 `trit_fsguard::save::write` 原子落盘；目标为硬链接/符号链接/特殊文件时拒绝并以退出码 2 退出，不写穿 victim。`pwaudit` 新增 `trit-fsguard` 依赖。
- `trit-build --verify-c` 写入 `direct_check.c` 改走 `trit_fsguard::save::write`，不再用裸 `fs::write` 跟随硬链接。
- 新增 `crates/pwaudit/tests/output_hardlink.rs`（2 条：硬链接拒绝 + 正常台账完整）与 `crates/trit-build/tests/verify_driver_hardlink.rs`（1 条真实 CLI 硬链接拒绝）；`scripts/mutants/pwaudit.json`、`scripts/mutants/trit-build.json` 各新增 1 条变异均 caught。
- `output_write_baseline.json` 74→72，`module_budget_baseline.json` 收紧 `direct/verify.rs` 112→111 并登记新测试。
