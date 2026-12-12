### Fixed（trit-ops 自旋池：worker 持 `Arc<Pool>` 的引用环 ⇒ 线程/栈/JoinHandle 永久泄漏）

- 共享状态拆成 `pool/shared.rs` 里的 `Shared`（epoch / pending / panicked / stopped / job / run_lock），worker 只持 `Arc<Shared>`，不再持 `Arc<Pool>`，引用计数能归零。
- `impl Drop for Pool`：置 `stopped`、bump epoch 唤醒自旋、逐个 `join`；最后一个 `Arc<Pool>` 落地即回收全部 worker（此前 `Drop` 永不执行）。
- `run` 的派发/收尾已全部改走 `self.shared.*`；主线程 panic 仍在等齐 worker 之后再 resume，`run_lock` 不中毒。
- 新增 `pool/lifecycle_tests.rs` 三条：`drop` 后 `alive == 0`（8 轮）、建/跑/丢 32 轮不累积、常驻池在 drop 前 worker 数正确。测试面 181 单位 / 4849 条。
