### Changed（TSan 罩到免疫服务端与调度器）

- `tsan.yml` 多两段真机交错：`trit-immune server::`（每连接一线程 + 并发位上界 + handler panic 的展开，ASan 已罩同一路径，这里补数据竞争那一半）与 `trit-schedule --lib`（多 worker 调度、preempt/cancel 与 checkpoint 的跨线程交接）。
- `paths` 同步补上 `crates/trit-immune/src/server/**` 与 `crates/trit-schedule/src/**`，改这两个 crate 时该 job 会真的触发。
