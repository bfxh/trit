### Fixed（parts-guard 日志管道排空）

- `parts_guard::tee` 在日志路径被 `guard_io::reject_symlink` 拒绝时不再提前返回，而是继续读取并丢弃子进程的 stdout/stderr，避免管道写满导致训练子进程阻塞。
- 新增回归测试覆盖被拒绝日志仍排空 1 MiB 输入，以及正常普通文件日志仍原样落盘。
