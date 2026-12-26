### Fixed（补齐 Lean 证明域触发清单）

- 把 `scripts/lean_engine_matrix.json` 中已建模、但未进 `.github/lean-scope.txt` 的 8 个 Rust 源路径补进证明域：
  `trit-core/src/{ast,bulk}.rs`、`trit-eval/src/{eval,simplify}.rs`、`trit-ir/src/{lib,passes}.rs`、
  `trit-ops/src/{pack,simd}.rs`。这些实现改动现在会触发 Lean 证明 job，而不再只靠矩阵静态校验。
- `.github/lean-crates.txt` 的 `trit-eval`、`trit-ops` 从 `none` 改为 `proven`，与证明域保持一致。
- 两个 crate 入口下没有 Lean 模型的兄弟模块（16 条）显式登记进 `.github/lean-pending.txt`；
  `scripts/lean_lib_baseline.json` 同步收紧，移除已被证明域/未证明面认领的 `trit-ir/src/{passes,skeleton}.rs`。
