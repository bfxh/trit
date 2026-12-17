### Fixed（恢复快照符号链接边界）

- `BackupVault::restore` 与 `capture` 不再跟随符号链接：快照根、快照内条目及 `base` 下祖先目录的符号链接会被拒绝，捕获源为符号链接时跳过；写回继续走 `trit_fsguard` 的真实目录检查与原子写，硬链接目标不会被写穿。
