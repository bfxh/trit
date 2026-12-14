### Test（池 worker 起停进 Miri/TSan/ASan；半途 spawn 失败的回收路径可注入）

- `workers::start` 拆出 `start_with(shared, n, spawn)`：`spawn` 是唯一平台差异点，测试可以传「第 3 个必失败」的实现，把 `Err` 分支的「停表 + join 已起的 + panic」真正跑一遍——#1386 修了这条路径，但没有可注入的失败点，等于写了没被证明。
- 新增 `crates/trit-ops/src/pool/workers_tests.rs` 收三条用例（worker 数对得上 / 无作业唤醒不递减 `pending` / 起步失败回收已起的），`workers.rs` 从 81 行收到 67 行。
- `miri.yml` / `tsan.yml` / `asan.yml` 各加一步 `--lib pool::workers`：这几条此前只在普通测试里跑，sanitizer 的过滤器（`pool::tests`、`pool::lifecycle_tests` 等）都盖不到。
- 变异登记 +1（`Err` 分支不回收已起的 ⇒ 半池 worker 永久自旋），本地 `caught`：把 `stop(shared, handles)` 换成 `drop(handles)` 后 `strong_count` 当场判红——`alive` 计数器在 worker 还没起跑时仍读 0，会把这个泄漏放过去，所以钉的是 `Arc<Shared>` 的引用数。
