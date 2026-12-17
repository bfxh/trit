### Fixed（`splat-render` 输出写盘统一走 fsguard，拒绝硬链接写穿）

- `crates/trit-splat/src/bin/splat-render` 的 RGB PNG、深度 PNG、PSNR JSON 与 `SPLAT_DUMP` 四个写点全部改走 `trit_fsguard::save::write`：先在内存里完成 PNG/JSON 编码，再原子替换目标，拒绝符号链接、特殊文件与硬链接，不再用 `File::create` / `std::fs::write` 直接截断目标。
- 删除 `splat-render` 生产路径上重复的手工符号链接检查（`guard::reject_symlink` 仅保留给既有单测），避免守卫与真正落盘之间留下 TOCTOU 窗口。
- 新增 `crates/trit-splat/tests/splat_output_hardlink.rs`，用真实 `splat-render` 进程覆盖四种输出的硬链接目标，确认进程拒绝写入且共享 inode 的 victim 内容保持原样；同步补 4 条变异，均被对应集成测试抓住。
- `scripts/output_write_baseline.json` 收紧 4 个裸写点（108 → 105 sites）；`scripts/module_budget_baseline.json` 收紧变动文件行数并登记新测试。