### Changed（模块预算债务拆分：自动生成向量拆成七段）

- `lean/TritFormal/WspVectorsPlan.lean` 1857 → 537 行：保留 Rust 生成器产出的顶层
  `Case` / `PatchCase` / `JournalCase` / `NetCase` 定义与尾部 `*_agree` 定理；新增
  `WspVectorsPlanVerify.lean`（520 行，`PlanVerify` / `GaugeAlign` / `PlanRow` /
  `PlanLift`）、`WspVectorsPlanIndex.lean`（512 行，索引 JSON / wire / repair core /
  gauge choices）、`WspVectorsPlanDeep.lean`（411 行，候选 / 搜索 / 深层搜索 / 错误 /
  类型 / 行搜索向量），后两者导入前序分段以保持声明顺序。
- `lean/TritFormal/WspVectorsRuntime.lean` 1451 → 548 行：保留几何 / 扫描 / 索引读 /
  索引 IO / `ProgramVectors`；新增 `WspVectorsRuntimeNet.lean`（603 行，`NetF32Vectors` /
  `NetRestVectors` / `RepairSearchVectors`）与 `WspVectorsRuntimeWeight.lean`
  （379 行，四段 `WeightProgram*Vectors`），后者链式导入前者。
- `scripts/wsp_lean_align.py`：把 `WSP_VECTOR_PARTS` 扩为七个并行分段，增加每段基础
  导入 `WSP_VECTOR_BASES`；兼容伞 `WspVectors.lean` 只保留七段导入（11 行），不再
  重复抄写 29 条底层导入。`lean/TritFormal.lean` 改为导入两段末级续篇
  `WspVectorsPlanDeep` / `WspVectorsRuntimeWeight`，行数保持 765。
- `crates/trit-wspace/examples/lean_vectors/weight_program_tx.rs`：生成的
  `ReportCase` 删除未参与 `agree` 的 `name` 字段（17 → 16 个字段），满足单类型
  公开面上限；向量内容和断言不变。
- module budget 超限债务 4 → 2；`lake build TritFormal`（650 jobs）通过。
