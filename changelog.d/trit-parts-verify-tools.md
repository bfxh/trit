### Changed（构建：trit-parts 复核器改为 verify-tools feature）

- `trit-parts` 新增 `verify-tools` feature：8 个资产/场景/对象/GLB/预览复核 bin 设 `required-features = ["verify-tools"]`，默认 `cargo build --workspace` 少链接 8 个 bin；实测 unit 累计 1159.8s→920.3s（-20.6%），墙钟 61.8s→55.3s。
- CI（clippy / nextest / MSRV test）与 `scripts/dev.py` 在作用域含 `trit-parts` 或全量时显式启用 `--features trit-parts/verify-tools`，保留 bin 内 27 条单测；`docs/engineering/BUILD-PERF.md` §13/§14.1 同步更新。
