### Changed（构建：trit-ops 工具 bin 改为 bench-tools feature）

- `trit-ops` 新增 `bench-tools` feature：`bench`、`bench_affinity`、`bench_tryte`、`scorecard` 四个工具 bin 设 `required-features = ["bench-tools"]`，默认 `cargo build --workspace` 少编译/链接 4 个 bin；实测 249→245 unit、40→36 个 bin 链接，trit-ops 合计 34.2s→5.3s。
- CI（clippy / nextest / MSRV test / thread-sweep）与 `scripts/dev.py` 在作用域含 `trit-ops` 或全量时显式启用 `--features trit-ops/bench-tools`，保留 bin 内 13 条单测；`scripts/mutants/trit-ops.json` 的 bin 变异条目与 `mutation_check.py` 基线自检同步转发 features；README、SCORECARD 与复算文档命令同步补充 feature。
