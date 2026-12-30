### Added

- `TritFormal.WSP.SkipConn` 补上 2×2 残差层的 gauge 反例：`resid2x2` / `resid2x2Neg` / `plain2x2` / `plain2x2Neg` / `twoLayer2x2`，以及 `resid2x2_forward`、`resid2x2_negated_forward`、`resid2x2_negate_breaks` 三条 `decide` 定理。数值与 `crates/trit-wspace/tests/resid_gauge.rs` 同一组：原网输出 `(1,0)`，取反后 `(1,-1)`。
- 1×1 的 `skip_negate_row_breaks` 仍是更小的锚点；2×2 版本给 Rust 侧 `GaugeRule` 守卫提供逐位同形的复核，`lake build` 仍 326 jobs。
