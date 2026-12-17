### Fixed（trit-orch 写盘统一走 fsguard：拒绝硬链接/符号链接写穿）

- `DeliveryJournal::save`、轨迹半行恢复、水位、轨迹锚点、影子锚点与 `tritdb-cas` 锚点 sidecar 全部改走 `trit_fsguard::save::write`：先拒绝目标符号链接/硬链接/特殊文件，再用同目录唯一临时文件原子替换，不再依赖可预测的 `.<pid>.<seq>.tmp` 或 `json.tmp`。
- `DeliveryJournal::save` 同时用 `trit_fsguard::dir::ensure_dir` 建目录；被拒绝时返回 `InputParse` / `TraceIo` 并保留 victim 原内容。
- 删除不再使用的 `io_atomic` 模块；新增 `tests/output_write_hardlink.rs` 7 条真实硬链接集成测试，`scripts/mutants/trit-orch.json` 新增 6 条变异均 caught。
- `output_write_baseline.json` 109→100，`module_budget_baseline.json` 收紧并登记新测试。
