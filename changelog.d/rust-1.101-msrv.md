### Changed（Rust 工具链与 MSRV 升到 1.101）

- `workspace.package.rust-version` 由 1.89 抬到 1.101（`crates/trit-immune/Cargo.toml` 同步）。
- CI `MSRV (1.89)` job 更名为 `MSRV (1.101)`，改钉 `dtolnay/rust-toolchain@4c1076c`（1.101 分支）；
  `.github/required-checks.txt`、分支保护的必需检查名、PR 模板、CONTRIBUTING / README / RUST-UPDATES 同步。
- 未动：`kani.yml` / `proptest.yml` / `verus.yml` 的 `toolchain: "1.100.0"` 由 Verus 0.2026.11.22 绑定；
  Lean 工具链已在最新正式版 v4.37.1（`lean/lean-toolchain`、`interop/lean/lean-toolchain`）。
- 验证：Rust 1.101.0 下 `cargo clippy --workspace --all-targets --locked -- -D warnings` rc=0（154.6s）。
