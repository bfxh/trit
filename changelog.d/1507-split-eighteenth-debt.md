### Changed（模块预算债务拆分：cell 单步续篇与权重语义续篇）

- `lean/TritFormal/WSPLogicCellAny.lean` 1194 → 690 行：单步 `cell_step_any`、
  任意符号序列 / `encode3` 串轨迹桥、三值接受桥、起点归一化与 0 步
  `initial_state` 对齐证明拆到 `lean/TritFormal/WSPLogicCellAnyStep.lean`
  （487 行）。原文件保留 AND/OR 层构造、逐行求和与支撑集工具，并改用
  `cellL1_sum` / `cellL2W_unknown_off` / `cellL2_sum` 三件套锚点；续篇保留原
  `any_beq_true_of_mem` / `hasTarget_ne` / `runCellAccept_any_wf` 三件套。
- `lean/TritFormal/WSPWeightProgram.lean` 1209 → 773 行：`mapLast`、`setTrit`、
  `applyReadout`、`LowRankGate` 与 `applyGate` 的语义步骤权重效果证明拆到
  `lean/TritFormal/WSPWeightProgramSemantics.lean`（461 行）。原文件保留协议
  模型、验收/回滚与证书校验分类及三件套锚点；新模块补
  `gateLayer_sets_target` / `readout_none_iff` / `applyGate_target` 三件套。
- `lean/TritFormal.lean` 与 `WSPLogicCompileAny` / `WspVectors` /
  `WspVectorsPlan` / `WspVectorsRuntime` 的导入改指新续篇模块（续篇模块直接
  import 原基础模块）；`crates/trit-wspace/examples/lean_vectors/scaffold.rs`
  生成头同步改导入并重生成 `WspVectorsPlan.lean`。
- module budget 超限债务 9 → 7；`lake build TritFormal`（622 jobs）通过。
