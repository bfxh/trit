### Fixed（`trit-net` 输出改走 fsguard 原子写）

- `format encode --out` 与 `calibrate --emit-rules` 去掉 `reject_output` 后直接 `std::fs::write` 的 check-then-write 路径，统一改为 `trit_fsguard::save::write`：既拒绝硬链接/符号链接/链接祖先，也通过同目录独占临时文件原子替换，消除检查与打开之间的 TOCTOU。
- 新增跨平台 `crates/trit-net/tests/calibrate_emit_rules_hardlink.rs`，与既有 `format_output_hardlink.rs` 一起覆盖两条硬链接写穿路径；两条对应 mutation 均被抓住，`output_write_baseline.json` 收紧 2 个写点。
