### Changed（构建：trit-cli 集成测试 target 按域合并，56 → 8）

- `crates/trit-cli/Cargo.toml` 设 `autotests = false`，把顶层 56 个 `tests/*.rs` 按域在 `tests/groups/` 下合并成 8 个显式 `[[test]]` target；原测试文件与断言不删改，nextest 测试总数保持 321（8 个集成 target + 单测）。
- 多个原测试文件各自 `#[path = "support/bin.rs"] mod bin;`，分组后的 wrapper 顶层加 `#![allow(clippy::duplicate_mod)]` 以通过 clippy；`docs/results/LESSONS.md` 的复算命令改为 `--test cli_core capacity_exec`。
- 同机独立空 target 实测 `cargo test -p trit-cli --no-run --locked`：干净构建 69.7s → 33.4s，target 779.9 MB → 410.3 MB，`debug/build/trit-cli` 下 exe 58 个 / 503.5 MB → 10 个 / 134.1 MB，nextest suite 57 → 9；实跑 `cargo test -p trit-cli --locked` 与 `cargo nextest run -p trit-cli --locked` 均 321 passed / 0 skipped。`BUILD-PERF.md` 新增 §18。
