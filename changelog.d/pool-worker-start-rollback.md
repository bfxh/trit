### Fixed（池 worker 起不来时不再漏线程；`pending` 不再被无作业唤醒减成 `usize::MAX`）

- `Pool::new` 原来用 `std::thread::spawn` 起 worker：第 k 个起不来时前 k-1 个已经握着 `Arc<Shared>` 在自旋，panic 展开只放掉 `Pool`，那些线程没人停表、没人 join ⇒ 线程 + 默认 8 MiB 栈永久留下，还一直烧 CPU。改用 `Builder::spawn` 拿到 `Err`，先停表 + bump epoch + join 已起的，再把失败抛上去（建池失败没有降级形态，但不能顺带漏半个池的线程）。
- `pool/spawn.rs` 由 `pool/workers.rs` 取代（`Handle` / `start` / `stop`），`stop` 同时是 `Drop` 的收尾；危险门 `thread-spawn-panic` 里 `pool/spawn.rs` 那条 allow 随之删除——产品代码里不再有会 panic 的 `std::thread::spawn`。
- `handles` 从 `Mutex<Vec<Handle>>` 收成 `Vec<Handle>`：它只在建池期与 `Drop`（`&mut self`）被动，锁和「锁中毒了还要 join」那条路一起消失。
- 修 `worker_loop` 的 `pending` 回绕：递减原来在 `if let Some(job)` 之外无条件执行，`Drop` 的 bump epoch 把 worker 唤醒时 job 槽已是 `None`，会把 `pending` 从 0 减成 `usize::MAX`；`wait_pending` 的条件正是 `pending != 0`，一旦发生就是永久自旋。现在只有真领到作业才递减。
- 新增两条用例：`start_brings_up_one_worker_per_extra_thread`（worker 数对得上、`stop` 后 `alive` 归零）、`waking_without_a_job_does_not_underflow_pending`（去掉守卫实测读到 `18446744073709551614` 判红）；变异登记同步加两条（少起一个 worker / 无作业也递减）。
