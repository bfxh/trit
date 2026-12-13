### 单线程池的成环用例进 Miri/TSan；同池自锁也进 Miri

`crates/trit-ops/tests/pool_single_cycle.rs`（三条：经单线程池绕回有锁池 → 拒；单线程链 → 拒；
纯 n=1 互递归 → 放行）此前只在常规单测里跑，现在同时进 Miri 与 TSan——单线程池没有 `run_lock`，
但它的 `run` 仍是等待链上的一环，边标错就会在真机上假死或误杀。

`pool::nested::tests`（同池自锁拦截 / 跨池放行）补进 Miri：标记是 thread_local，Miri 盯它的
生命周期与作业线程的读写。两者本地 `cargo miri test` 均绿（3 + 2 条）。
