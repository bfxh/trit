### Fixed（作业槽收尾不再毒化 run_lock）

- `Pool::run` 收尾改为先把作业 `Arc` 从槽里 `take` 出来，释放 `run_lock` 后再丢；闭包捕获值的 `Drop` 若 panic，不会再毒化池锁。
- 新增 `tests/pool_poison.rs`：`DropBomb` 在收尾时 panic，断言池仍可继续 `run`；旧实现会在此用例上因 `PoisonError` 失败。
