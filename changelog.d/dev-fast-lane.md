### Added（本地开发快车道：`scripts/dev.py fast` / `ci`）

- 新增 `scripts/dev.py`：`fast` 复用 `scripts/ci_scope.py` 的依赖图与反向闭包算受影响 crate（包含已提交、暂存、未暂存与未跟踪改动），按顺序运行逐包 `cargo fmt -p <pkg> -- --check`、受影响 crate 的 clippy 与 nextest；`ci_scope` 判定 `only_docs`（如只改文档）时跳过 Rust 门。
- `ci` 模式对全工作区复用同一套 fmt / clippy / nextest 并补 doctest；`scope` 子命令只预览决策，不写 `.cargo/config.toml`、不加 cargo alias。
- `ci.yml` 的 check job 无条件运行 `scripts/dev.py --self-test`；补充 7 条脚本变异、self_update 审面豁免、test_surface 基线与 `BUILD-PERF.md` §13 说明。
