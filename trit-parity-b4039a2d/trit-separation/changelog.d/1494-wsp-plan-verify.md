### Added（wspace：编辑计划验证器的 Lean 小内核）

- `TritFormal.WSPPlanVerify`：把 `trit_wspace::plan::verify_plan` 的验证器建成 Lean 布尔内核，覆盖层 / 网络残差前向、`RowCheck` / `PlanStep` / 事务性补丁应用、步骤唯一性与前后字段一致性、改动数、补丁重新编译一致性以及最终 `oracleExact`。
- 证明 `verifyPlan_sound`（接受 ⇒ 补丁一致且可应用、步骤唯一、每条 `stepOk` 与最终 oracle 命中）、`verifyPlan_oracle_exact`（接受 ⇒ 应用补丁后的网络在每个验证样本上逐位精确命中）与 `verifyPlan_row_checks_sound`（接受 ⇒ 每个步骤的每条行见证 pre-activation / 目标成立）。
- 附最小 1×1 夹具的四条 `decide` 定理：正确恒等步骤被接受，篡改改动数 / 行见证 / 补丁时被拒绝。
- 根 `TritFormal.lean` 补导入与模块地图；未改 Rust 代码，`crates/trit-wspace/src/plan/**` 因尚未接入 `wsp_lean_align.py` 向量对拍继续留在 `.github/lean-pending.txt`。

