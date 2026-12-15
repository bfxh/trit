### Fixed（trit-ops：残留作业的 Drop 不再跑在展开里，杜绝 double panic abort）

- `Pool::run` 开头会先清掉上一次没收尾留下的作业（`job` 槽为 `Some`）。原来那条路是 `assert!(finished.is_none())`：断言在**持有 `run_lock` 时** panic，而那个 `Arc<Job>` 要到展开时才被丢掉——里面装的是用户闭包，Drop 就是用户代码。用户的 Drop 再 panic 一次，就是 double panic：进程直接 `abort`，不可捕获。
- 现在先把旧作业丢掉（`let leftover = lock(..).take().is_some();`，`Option` 在断言之前就析构），再 `assert!(!leftover, …)` 保留原本的"拒绝复用"告警。行为对齐：该拒绝的照样拒绝、池照样还能用，只有 abort 那条路没了。
- 新文件 `pool/residue_tests.rs`（40 行）：`leftover_job_is_dropped_before_the_panic` 把装着 `Probe` 的作业塞进槽里，`Probe::drop` 记下 `std::thread::panicking()`——断言它为 `false`（Drop 不在展开里跑），并断言拒绝一次之后池仍能 `run`。这条用例在旧写法上会红（`panicking()` 为真），且**不会** abort（Probe 的 Drop 本身不 panic）。
- 行数：`pool.rs` 守 117 行上限（`Drop` 里那段解释并进 `Pool` 的文档：不碰锁 ⇒ 没有「锁中毒还要 join」那条路），`workers.rs` 仍 67 行。
- `scripts/god_object_surface.json` 登记新类型 `pool/residue_tests.rs::type::Probe`（0 个 pub 字段），职责面棘轮不再判 UNCAPPED。
- 变异 +1：`ops-pool: 残留作业留到展开里才丢（double panic 就 abort）`；另两条 `pool.rs` 的旧锚点跟着 `finished` 的 `let` 前缀更新。
