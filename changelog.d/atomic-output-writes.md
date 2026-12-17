### Fixed（输出写盘：trit-fmt --write 接入 fsguard）

- `trit-fmt --write` 原先直接调用 `std::fs::write`，只检查了符号链接，硬链接输入会改写共享 inode 的受害文件；现改用 `trit_fsguard::save::write`，原子替换并拒绝符号链接/硬链接/非普通文件。
- 新增 `cli_write_hardlink` 集成测试与对应 mutation 用例。
