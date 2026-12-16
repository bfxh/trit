### Added（wspace：权重程序协议与语义编辑 `ReadoutEdit` / `LowRankGate`）

- 新增 `crates/trit-wspace/src/weight_program.rs`（子模块 `weight_program/digest.rs`、`policy.rs`、`semantic.rs`）：定义 `WeightProgram`、`ProgramStep`（`Gauge` / `ReadoutEdit` / `LowRankGate`）、`CertificateLevel`（`Exact` / `Local` / `Empirical`）、`ProbeRule`（`Equal` / `NonRegression` / `Improvement`）、`Certificate`、`AcceptancePolicy`、`ProgramReport` 与事务式入口 `apply_program`。
- `ProgramStep::Gauge` 由 `WeightProgram::from_canonicalization` 包装 `canonicalize_with_rules` 的规则，程序级别 `Exact`；`ReadoutEdit` 修改输出层单个 readout 权重，级别 `Local`；`LowRankGate` 对隐藏层做秩 1 外积（行集合 × 列集合）门控，级别 `Empirical`。整段程序取最弱步骤级别。
- `apply_program` 在工作副本上顺序执行全部步骤，可选探针按 `ProbeRule` 验收（`Equal` 前向逐位相等、`NonRegression` 失配不增加、`Improvement` 失配严格下降），生成绑定程序摘要、执行前后权重校验和、前向行为/失配见证和证书封签的证书；`Empirical` 程序必须有探针；验收通过才提交，`Exact` 策略可拒绝低级别程序并整体回滚。
- `Certificate::verify` 拒绝被篡改的证书字段（封签不一致）、过期权重摘要、与当前程序/权重不符、级别不符与见证不完整的证书。
- 测试：`tests/weight_program.rs` 覆盖 canonicalize `Exact` 证书与前向逐位不变、证书摘要/级别篡改、权重摘要过期、中间步骤越界回滚；新增 `tests/weight_program_semantic.rs` 覆盖 `ReadoutEdit` 的 `Local` 接受 / `Exact` 拒绝、Local 探针退化拒绝回滚、`LowRankGate` 的 `Empirical` 严格改善接受、无改善拒绝与无探针拒绝。
- `.github/lean-pending.txt` 登记 `weight_program.rs` 与 `weight_program/**` 为尚未 Lean 建模的 Rust 协议面；`scripts/module_budget_baseline.json` 登记拆分后的新文件并收紧主文件上限。
