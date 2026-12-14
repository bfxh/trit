### 把 #1363 的两条集成用例钉进 Miri / TSan / ASan

`tests/pool_inline_alias.rs` 证明「两个线程同时内联同一个 n=1 池」不会被等待图误判成环，
`tests/pool_deadlock_chain.rs` 证明「A→B 两层嵌套但不成环」必须放行。此前这两条只有普通
测试在跑，现在 Miri、TSan、ASan 三段都显式执行；工作流触发路径也补上
`crates/trit-ops/tests/pool_*.rs`：以后改这些集成用例，三者会自动跟着跑。
