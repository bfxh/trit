### Added（wspace：canonical choices 逐分支对拍与 plan 深层残差 / 错误门）

- 新增 `crates/trit-wspace/src/gauge/canonical/choices_probe.rs`：把 `choices_at_min_layer_key` 的行表、`allowed`、`kept` 与 `skipped` 抽成探针并导出 `lean_choices_probe`，原函数委托探针。
- 新增 `lean/TritFormal/WSPGaugeChoiceFast.lean`：用结构递归 `unrankFuel` / `candidateLayerFast` / `rowAllowedFast` / `choicesAtMinLayerKeyFast` 建可执行模型，证明 `choicesAtMinLayerKeyFast_eq` 与原定义逐位一致；`WspVectors.lean` 的 `GaugeChoices` 段用 7 个夹具逐例 `decide` 对拍 Rust 的行表、预筛表与 `(kept, skipped)`。
- 新增 `lean/TritFormal/WSPPlanErrors.lean`：建模 `PlanError`、`checkArch`、`rowError` 顺序（行号越界 → 残差非方阵 → 约束输入宽度）与 `planGate`（`check_arch` 优先，其次首个残差坏层），证 `rowError_outOfBounds_first` / `rowError_residual_before_constraint` / `planGate_of_checkArch` / `planGate_residual` / `verifyPlan_false_of_applyPatch_none`；`WspVectors.lean` 的 `PlanErrors` 段由 `examples/lean_vectors/plan_errors.rs` 真跑 `check_arch` / `solve_row` / `plan_edits_detailed` 的 12 个错误门用例逐例对拍。
- 扩展 `examples/lean_vectors/plan_deep.rs` 与 `WspVectors.lean` 的 `PlanSearchDeep` / `PlanLiftDeep` 段：3 层残差（两层恒等残差 + 输出层）成功用例、隐藏候选耗尽失败用例（`HiddenCandidatesExhausted`）与逐步 `makeStep` 对拍。
- 根 `TritFormal.lean` 补两模块导入与模块地图行；`.github/lean-scope.txt` 纳入 `crates/trit-wspace/src/gauge/canonical/choices_probe.rs`；`module_budget_baseline.json` 登记 4 个新 Rust 文件并收紧 `canonical.rs` / `lean_vectors.rs`；`WSP-HANDOFF.md` 基线更新到 `bbe3cdf8`（#1524）并新增 §4.14。
