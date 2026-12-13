### Fixed（锁中毒后池能自愈，Miri/TSan 覆盖面补齐）

- 取锁统一走 `pool/lock.rs`：`Mutex` 中毒不再 `unwrap` 直接红——一次持锁 panic 不会把池变成永久不可用，而是取回内部值继续用。`run_lock` 与作业槽都改走它。
- `Pool::run` 拿作业槽时先 `take` 掉上一轮可能残留的作业并在锁外释放，收尾也不再在锁内丢闭包捕获值（`Drop` 是用户代码）。
- 新增 `pool::poison_tests` 两条：人为毒化 `run_lock` / 作业槽后，池仍能完成一次 `run`。
- `miri.yml` 加 `pool::poison_tests`；`tsan.yml` 加 `pool::nested::tests` 与 `pool::poison_tests`。
