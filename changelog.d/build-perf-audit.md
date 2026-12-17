### Changed（构建性能：dev 关闭增量缓存 + sccache 热命中记录 + clap 审计）

- `[profile.dev]` 显式 `incremental = false`（本地可用 `CARGO_INCREMENTAL=1` 覆盖）：同机复测干净构建 64.2s→38.6s、touch `trit-core` 重编 102.9s→21.8s；`docs/engineering/BUILD-PERF.md` 新增 §15 复测数据。
- `BUILD-PERF.md` §8 补 Windows sccache 热命中复核（469 hits / 89.16%，0 errors），保留配置并注明墙钟收益尚未被同作用域 A/B 证实。
- `BUILD-PERF.md` §16 记录 clap / windows-sys feature 审计：5 个 CLI crate 收窄 clap 默认 feature 可少 8 个编译单元、首轮冷构建约 -5.6s，但会去掉 help/错误着色，保持默认不改。
