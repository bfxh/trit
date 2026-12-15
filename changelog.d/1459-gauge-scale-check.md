### Added（`lean`：`setScale` 的位模式门接上 `SafeChecked`）

- 新模块 `lean/TritFormal/WSPGaugeScaleCheck.lean`：`ScaleGate n k row b` 把 Rust `check` 的两半前提并起来——层存在、`row < L0.rows`、`F32Bits.checkScale b = true`。
- `scaleGate_bits_iff`：`checkScale` ⇔ 符号位 0、指数域非全 1、位模式非零；这是 `is_finite()` / `> 0.0` 的纯掩码形式。
- `scaleGate_safeChecked`：给定 `toRat : Bits → Rat` 且它把通过的位模式解成正数，`ScaleGate` 推出 DSL 的 `SafeChecked`；`safeChecked_scaleGate` 反向带 `∃ b, v = toRat b`——`Rat` 的 `1/3` 没有 f32 位模式。
- `gate_*` 12 条 `decide` 表与 `2×2` 单层上的行 / 层越界、NaN 反例；Rust 锚点 `crates/trit-wspace/tests/gauge_scale_check.rs` 走同一张表，另加 `seq` 逐条检查。

### Gates

- `lake build` 326 jobs；`scripts/lean_axioms.py` 169 文件、0 sorry / 0 axiom、`native_decide` 22/22；`scripts/lean_scope.py --verify` 29/29 + 7/7。
- `cargo test -p trit-wspace` 全绿；`module_budget` 登记新测试 68 行；`test_surface` 绿。
