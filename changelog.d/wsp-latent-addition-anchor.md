### Added（#11 加法实验的 Lean 锚点）

- 新增 `lean/TritFormal/WSPLogicAddition.lean`：模型化阈值行/门行/逐列进位链，证 `addition_net_eq_ref`、`addition_carries_eq_ref`、`addition_forced_eq_ref` 与负结果 `forced_carry_changes_output`；根导入与模块地图同步。
- 边界：模型级行族/逐列语义，不逐位复刻 21,614 个权重；Rust 声明域穷举读数不变。
