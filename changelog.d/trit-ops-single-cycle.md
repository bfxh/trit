### Fixed（单线程池也进跨池等待图）

- `deadlock::enter` 移到 `n == 1` 内联分支之前：单线程池没有 `run_lock`，但它的 `run`
  仍是父池等待链的一环，父池的锁可能经它绕回（A(2线程) 作业里跑 B(1线程)，B 作业里再跑 A）。
- 等待边带 `locked` 标记：只有含锁边的环才判死锁；纯 `n == 1` 的互相递归是内联递归，
  靠自身终止，允许它跑。
- 测试：新增 `tests/pool_single_cycle.rs`——单线程池成环 panic、单线程链成环 panic、
  纯单线程互相递归正常返回；`nested` 的测试拆到 `nested_tests.rs`，等待图拆到
  `deadlock/graph.rs` 守行数棘轮。
