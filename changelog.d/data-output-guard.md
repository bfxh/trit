### Fixed（`trit-data label` 与通用 jsonl 输出硬链接写穿）

- `label --jsonl` 生成的 `label.csv` 不再只检查符号链接后直接 `fs::write`，改为过 `trit_fsguard::save::write` 的输出闸门与原子替换：预先指向包外文件硬链接的 `label.csv` 会被拒绝，受害者内容保持原样。
- `label --apply` 以及 `lang` / `gate` / `decon` / `pipeline` 等共用 `write_lines` 的 jsonl 输出同样改走 `trit_fsguard::save::write`，并删掉只做 check-then-write 的 `commands/output.rs` 包装；输出目录创建统一改用 `trit_fsguard::dir::ensure_dir`。
- 新增 `crates/trit-data/tests/label_output_hardlink.rs` 覆盖 CSV 与 apply jsonl 两条硬链接写穿路径；两条对应变异均被测试抓住，并同步收紧 `output_write_baseline.json`（109 → 107 sites）。
