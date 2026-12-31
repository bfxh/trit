### Proof coverage for trit-ops `pool/**` internals

- 新增 `lean/TritFormal/Spec/PoolInternalsSpec.lean` 与 `lean/TritFormal/PoolInternalsRefines.lean`：覆盖 `shard` 饱和分片、`backoff` 自旋阈值、`nested` 线程标记与 Guard 恢复、`deadlock` 节点/等待图/locked 边判环、`workers` 首次失败回收与 stop、`shared::worker_loop` 的 stopped 退出/epoch 重置/仅持有 job 时递减 pending、`rows` 线程阈值与分片路由，以及 `global`/`lock`/`thread_key`/`job`/`run_lock` 辅助语义；顶层 `PoolInternalsRefines` 组合为 9 个字段。
- 新增 `crates/trit-ops/src/pool/lean_pool_internals_anchor_tests.rs` 代码级锚点（3 个测试，挂载于 `pool.rs` 内部测试模块），对拍 `usize::MAX` 分片边界、并行 `par_rows_mut` 行覆盖、同池嵌套 panic/跨池放行、含 locked 边等待环 panic、worker spawn 失败回收与 `worker_loop` pending 递减。
- 登记矩阵第 48 项 `trit-ops-pool-internals`（13 个 `source_paths`）、新增 2 条反向变异（总数 97）、choice-free TARGETS 第 46 个模块；`.github/lean-scope.txt` 纳入 `pool/**`，`.github/lean-pending.txt` 从 4 条降到 3 条；同步 `docs/README.md`、`docs/engineering/LEAN.md`、`docs/engineering/VERIFICATION.md`、`docs/engineering/ENGINE-PROOF-MATRIX.md` 与基线。
