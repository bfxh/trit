### Fixed（`trit-parts` 断点与 TPM1 保存改走 fsguard，消除可预测 `.tmp` 硬链接写穿）

- `state::save`（`TPNT3` 断点）与 `TpmModel::save`（`TPM1` 部署包）不再写同目录可预测的 `path.with_extension("tmp")` 再裸 `fs::write` + rename：改为整段内存编码后经 `trit_fsguard::save::write` 原子写目标（同目录 `create_new` 唯一临时文件 + rename），拒绝符号链接、特殊文件与硬链接目标。
- 新增 `crates/trit-parts/tests/tpm_output_hardlink.rs`（默认构建）与 `crates/trit-parts/tests/state_output_hardlink.rs`（`gpu` feature）：分别覆盖残留 `.tmp` 硬链接不被写穿（victim 保持原样且目标仍可回读）、目标本身为硬链接时保存返回含「硬链接」的错误。
- `scripts/mutants/trit-parts.json` 新增 2 条 TPM1 变异（绕过 fsguard 直接写目标、退回 `.tmp` 写盘），均被集成测试抓住；`scripts/output_write_baseline.json` 收紧 2 个裸写点（109 → 107 sites）；`scripts/module_budget_baseline.json` 收紧 `state/mod.rs`、`tpm.rs` 行数并登记两个新测试。