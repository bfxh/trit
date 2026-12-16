### Added（wspace：权重程序协议骨架 `WeightProgram` / `Certificate` / `AcceptancePolicy`）

- 新增 `crates/trit-wspace/src/weight_program.rs`：定义 `WeightProgram`、`ProgramStep::Gauge`、`CertificateLevel`（`Exact` / `Local` / `Empirical`）、`Certificate`、`AcceptancePolicy`、`ProgramReport` 与事务式入口 `apply_program`。
- `WeightProgram::from_canonicalization` 把 `canonicalize_with_rules` 产出的 `GaugeRule` 包装成程序；`apply_program` 在工作副本上顺序执行全部步骤，可选探针要求前后输出逐位相同，生成绑定程序摘要、执行前后权重校验和、前向见证和证书封签的 `Exact` 证书；验收通过才提交回原网，任一步失败或验收拒绝保持原网不变。
- `Certificate::verify` 拒绝被篡改的证书字段（封签不一致）、过期权重摘要和与当前程序/权重不符的证书。
- 新增 `tests/weight_program.rs` 四条测试：canonicalize 程序生成 `Exact` 证书且前向逐位不变；证书摘要/级别被篡改拒绝；权重摘要过期拒绝；程序中间步骤越界整体回滚。
- `.github/lean-pending.txt` 登记 `weight_program.rs` 为尚未 Lean 建模的 Rust 协议面；`scripts/module_budget_baseline.json` 登记新文件。
