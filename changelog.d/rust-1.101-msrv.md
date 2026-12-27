### Changed（Rust 工具链与 MSRV 升到 1.101）

- `workspace.package.rust-version` 由 1.89 抬到 1.101（`crates/trit-immune/Cargo.toml` 同步）。
- CI `MSRV (1.89)` job 更名为 `MSRV (1.101)`，改钉 `dtolnay/rust-toolchain@4c1076c`（1.101 分支）；
  `.github/required-checks.txt`、分支保护的必需检查名、PR 模板、CONTRIBUTING / README / RUST-UPDATES 同步。
- 1.101 首轮 CI 暴露的三处连带修复（fix forward）：
  - clippy 1.101 新 lint `manual_isolate_lowest_one`：`crates/trit-circuit/src/sat/coverage.rs`
    `uncovered & uncovered.wrapping_neg()` → `uncovered.isolate_lowest_one()`（1.101 起稳定）。
  - `agent-checks` job 与 `trit-thread-sweep.yml` 显式装当前 stable：ubuntu-latest 镜像预装 Rust 仍为
    1.100.1，低于 MSRV 时 registry 里真编译的 Rust 测试（C052 / C053 / C081…）会被 cargo 拒编。
  - 固定验证引擎：Kani `0.68.0` → `0.69.0`（beta-2026-12-22，首个 Rust 1.102 beta；0.68 的
    1.100.0-nightly 低于 1.101）；`scripts/verify.py` 的 Verus bridge 与 proptest 两条 `cargo test`
    加 `--ignore-rust-version`（仍跑在 Verus 固定的 1.100.0 上，这两项不是 MSRV 门）。
- 未动：`kani.yml` / `proptest.yml` / `verus.yml` 的 dtolnay `toolchain: "1.100.0"` 由 Verus 0.2026.11.22 绑定；
  Lean 工具链已在最新正式版 v4.37.1（`lean/lean-toolchain`、`interop/lean/lean-toolchain`）。
- 验证：Rust 1.101.0 下 `cargo clippy --workspace --features … --all-targets --locked -- -D warnings` rc=0
  （本地 2m32s，无 lint 报错；仅余 manifest unused-dependency 警告，不挡门）。
- 2026-12-27 PR CI 实测：`MSRV (1.101)` 绿；Kani 0.69.0 报告 12 项 pass 12；Verus `2354 + 206 verified, 0 errors`、
  bridge 3 项 pass 3；`agent checks (registry)`、`module budget` 绿。
