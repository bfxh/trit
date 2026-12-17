### Changed（文档：记录 cargo timings 编译耗时排查）

- `docs/engineering/BUILD-PERF.md` 新增 §14：在 24 核 Windows GNU 环境下用空 target 跑 `cargo build --workspace --locked --timings`（墙钟 99.7s、256 unit、累计 1996.5s），记录 47 个 `bin` 链接单元占累计时间 44.6%（`trit-parts` 14 个 bin 独占 286.2s）、最慢单点 `windows-sys 0.61.2` 63.5s 与最慢本地 crate 读数；列出把校验/基准 bin 改为 examples 或子命令等候选方向，明确不改 profile、依赖与语义。
