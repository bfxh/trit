### Added（自旋池的 loom 模型检查：`cargo test -p trit-ops --features loom --lib pool::loom_tests`）

- `trit-ops` 增加可选 `loom` 依赖与 `loom` feature：`pool` 模块的 `Arc`/`Mutex`/原子/线程/自旋在 feature 下整体换成 loom 版，业务代码零改动。
- `pool/loom_tests.rs`：2 线程池「派发 → 自旋等 pending → Drop 停表 → join」交给模型检查，覆盖 epoch/pending 的 Release/Acquire 握手与停表顺序。模型态 1 条、0.14 s 跑完。
- `Pool::worker_loop` 改为 `Shared` 的关联函数（收 `Arc<Shared>`）：loom 的 `Arc` 不支持 `self: Arc<Self>` 这种任意 self 类型。
- 作业句柄改为 sized 的 `Job(Box<dyn Fn>)`：`Arc<dyn Fn>` 依赖 `CoerceUnsized`，loom 的 `Arc` 没有。
- `Ptr`/`par_rows_mut` 拆到 `pool/rows.rs`（附「长度不整除」用例），`Ptr` 的 hazard 放行改挂新路径；新增两条变异（作业不调用、分片用整除）都被测试钉住。
- 新增 `.github/workflows/loom.yml`：只对 `crates/trit-ops/src/pool/**` 改动跑模型检查，其它 PR 不触发。
