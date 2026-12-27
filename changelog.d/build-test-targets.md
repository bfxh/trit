### Changed（构建：trit-build 集成测试 target 按域合并，33 → 6）

- `crates/trit-build/Cargo.toml` 设 `autotests = false`，把顶层 33 个 `tests/*.rs` 按域在 `tests/groups/` 下合并成 6 个显式 `[[test]]` target；原测试断言不删改，nextest 测试总数保持 264（260 run + 4 skipped）。
- `build_artifacts` / `build_cache` 多个原文件各自 `mod common;`，wrapper 顶层加 `#![allow(clippy::duplicate_mod)]`；`docs/reference/TERNARY-TOOLCHAIN.md` 与 `tests/bench_verilog.rs` 的复算命令改为新 target 名（`--test build_lower hdl`、`--test build_core build::`、`--test build_lower ... bench_verilog_table`）。
- 同机独立空 target 实测 `cargo test -p trit-build --no-run --locked`：干净构建 21.0s → 15.4s，target 415.2 MB → 208.0 MB，`debug/build/trit-build` 下 exe 35 个 / 298.9 MB → 8 个 / 91.8 MB，nextest suite 34 → 7；实跑 `cargo test -p trit-build --locked` 与 `cargo nextest run -p trit-build --locked` 均 260 passed / 4 skipped。`BUILD-PERF.md` 新增 §19。
