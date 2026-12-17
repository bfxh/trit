### Fixed（安全加固）

- `trit-redteam fuzz` 写 `harness.c` 与 `cases.bin` 时改用 `trit_fsguard::save::write` 原子替换，并拒绝符号链接与硬链接目标。
- 临时目录改用 `trit_fsguard::dir::ensure_dir` 创建；新增两项硬链接拒绝回归测试和对应变异检查。
