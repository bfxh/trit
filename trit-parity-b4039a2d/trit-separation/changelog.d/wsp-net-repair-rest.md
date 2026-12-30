### Added（wspace：net/ 与 repair/ 剩余路径的 Lean 模型与向量）

- 新增 `WSPNetRest.lean`：`biasF32` / `layerScales` / `restoreBiasF32` / `residualF` / `isResidualF`、64 位 `checkedAreaF`（`empty` / `overflow` / `ok area`）与 `forwardLayersF` / `forwardF` 残差跳连长度检查；配套 `net_rest.rs` 生成 `NetRestVectors`（访问器、面积护栏、`Net::forward` 正反例）。
- 新增 `WSPRepairCore.lean`：`defaultROpts` 默认选项、`isGtTwenty` / `softplusWith` 阈值与 libm 表查找、`softArg` 目标分支、`addTerms` / `energyLoop` / `energyF` 的 f32 顺序累加与 `10.0 × keep.loss`；配套 `repair_core.rs` 生成 `RepairCoreVectors`（options 1 条、softplus 17 条、energy 6 条）。
- `.github/lean-scope.txt` 纳入 `net/{access,residual,shape,state}.rs` 与 `repair/{energy,options,scope,softplus}.rs`，`lean-pending.txt` 移除对应 `net/**` / `repair/**` 条目；`lake build` 全量通过。
