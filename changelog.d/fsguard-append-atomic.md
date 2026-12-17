### Fixed（`trit-fsguard::save::append` 消除 check-then-open 窗口）

- `save::append` 不再在 `reject_output` 后直接用 `OpenOptions::append` 打开目标；改为先过闸读取旧内容，拼上追加段后走同目录独占临时文件 + 原子改名（`save::write`）。即使检查与打开之间目标被换成符号链接或硬链接，追加也不会写穿受害者 inode。
- 追加实现拆到 `save_append.rs`，保持 `save.rs` 原有模块行数预算；硬链接拒绝与两次追加保留旧内容的既有测试继续覆盖，并新增一条“丢掉旧内容”的 mutation 验证追加合并逻辑。
