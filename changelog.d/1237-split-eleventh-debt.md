### Changed（第十一批模块预算债务拆分）

- `lean/TritFormal/WgslMask2.lean` 850 → 608 行，保留受限源级累加模型、
  S2 切片、主安全包与 `proofTriple_WgslMask2_*` 三件套锚点。
- 新增 `lean/TritFormal/WgslMask2Slots.lean`（261 行）：只承载 K32 `mask2Slot`
  与 K16 `mask2Slot16` 的索引算术（除模恒等式、单射、界内与行偏置）；纯算术层
  仅依赖 `Init.Omega` 与 `Init.Data.Nat.Bitwise.Lemmas`。
- `lean/TritFormal.lean` 显式导入新模块；去掉一处文档空行抵消导入增长，
  根文件保持 919 行。
- module budget 债务 20 → 19；非 Rust 职责面债务 19 → 18；
  `WgslMask2` 公开职责面 73 → 38，新模块公开职责面 36。
- `lake build TritFormal.WgslMask2`、证明三件套门、
  `module_budget.py --self-test`、`god_object_surface_nonrust.py --self-test` 均通过。
