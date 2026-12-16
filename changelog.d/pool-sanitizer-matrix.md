### CI（三条池路径补齐 ASan，跨池成环补进 Miri：防住的要持续被证明）

- `asan.yml` 原来只罩 `pool::tests` / `lifecycle_tests` / `workers` / `rows` / `pool_inline_alias` / `pool_deadlock_chain`，同池自锁、锁中毒恢复、跨池成环、单线程池进等待图这四条只有 TSan 与 Miri 看着。ASan 缺的正是它们最危险的一帧：panic 展开时作业帧与 guard 还在不在。
- 补四步：`pool::nested::tests`、`pool::poison_tests`、`pool::deadlock::tests`、`pool_single_cycle`（都带 `-Zbuild-std`，与同文件其它步骤同口径）。
- `miri.yml` 补 `pool::deadlock::tests`：跨池成环这条此前只在真机上跑，判环失败会挂死而不是 UB；现在让 Miri 连边表在 panic 展开下的生命周期一起盯。
- 每步的过滤器都在本地 `cargo test` 上核过命中数（依次 2 / 2 / 1 / 3 条），不留「0 条测试的假绿步骤」。
