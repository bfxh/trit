### Added（wspace：`align_gauge` 的 Lean 模型与 Rust↔Lean 向量对拍）

- 新增 `lean/TritFormal/WSPPlanGauge.lean`：建模 `SignedPerm`、逐层 `transformLayer`、`rowMatches`、贪心 `matchRows`、残差耦合与输出层约束下的 `alignGauge`，并证明 `alignGauge_sound`（给出的置换表满足约束且能还原目标网络）。
- `lean_vectors` 新增 `gauge` 段：用真实 `Net` / `Layer::with_scales` / `with_bias_f32` / `align_gauge` 生成 10 个 `GaugeCase`（5 个接受、5 个拒绝），覆盖符号置换、残差层耦合、输出层恒等约束以及 scale / `bias_f32` / bias 不匹配；Some 用例同时断言 `GaugeAlignment::verify` 与 `apply == 目标网络`。
- `WspVectors.lean` 新增 `GaugeCase` 与 `gauge_align_agree`，由 Lean `alignGauge` 对同一组向量逐例 `decide`；`wsp_lean_align.py` 核对通过。
- `.github/lean-scope.txt` / `lean-pending.txt`：`plan/gauge.rs` 进入证明域，`plan/{candidates,lift,row,types}.rs` 继续留在 pending。
- `module_budget_baseline.json` 登记新文件 `examples/lean_vectors/gauge.rs`；`lean_vectors.rs` / `scaffold.rs` / `plan.rs` 的行数保持在既有棘轮上限内。
