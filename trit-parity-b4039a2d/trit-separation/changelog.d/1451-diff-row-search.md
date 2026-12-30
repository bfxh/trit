### Added（`trit-wspace`：`diff_exact` 的行级 gauge 搜索）

- `Patch::diff_exact` 先尝试行级对齐再退到逐点：新模块 `crates/trit-wspace/src/edit/exact/rows.rs` 的 `row_matches` 逐行比对三值、偏置、`scale` 位模式与 `bias_f32` 位模式（取反时三值与幅度一起翻、`scale` 不动，`-0.0` 与 `0.0` 因比位模式而可区分）。
- `gauge_ops` 逐位置贪心找可对上（或取反后对上）的行，需要时先 `NegateRow` 再 `SwapRows`，任何位置找不到就整体 `None`；`align` 把成功的编辑作用到 `work` 并写入补丁。
- `exact.rs` 收成门面：arch → 逐层 resid + `rows::align` → 追加残余逐点 → `mag::reconcile`，`mag.rs` 语义未改。
- 行为变化：`diff_exact` 不再只发逐点编辑，±0 差异可由一条 `NegateRow` 达成；`Patch::diff` 的产物约定不变。
- 新测 `tests/diff_exact_rows.rs`（可达性 / scale-only / 5×8 置换取反往返）与 `tests/diff_exact_rows_mag.rs`（纯幅度换位必须发 `SwapRows`；单点幅度改写仍拒绝）。

### Gates

- `cargo test -p trit-wspace` 全绿；`cargo fmt --check`、`clippy --tests -D warnings` 通过；`scripts/module_budget.py` OK（新文件 93 / 130 / 93 行已登记）。
- 变异登记 +2，均实跑 caught：「行级匹配不看幅度」→ `rows_differing_only_in_magnitude_still_swap`；「行级匹配取反后不翻三值」→ `every_permutation_with_signs_round_trips`。
