### Added（wspace：权重程序协议与语义编辑 `ReadoutEdit` / `LowRankGate`）

- 新增 `crates/trit-wspace/src/weight_program.rs`（子模块 `weight_program/digest.rs`、`policy.rs`、`semantic.rs`）：定义 `WeightProgram`、`ProgramStep`（`Gauge` / `ReadoutEdit` / `LowRankGate`）、`CertificateLevel`（`Exact` / `Local` / `Empirical`）、`ProbeRule`（`Equal` / `NonRegression` / `Improvement`）、`Certificate`、`AcceptancePolicy`、`ProgramReport` 与事务式入口 `apply_program`。
- `ProgramStep::Gauge` 由 `WeightProgram::from_canonicalization` 包装 `canonicalize_with_rules` 的规则，程序级别 `Exact`；`ReadoutEdit` 修改输出层单个 readout 权重，级别 `Local`；`LowRankGate` 对隐藏层做秩 1 外积（行集合 × 列集合）门控，级别 `Empirical`。整段程序取最弱步骤级别。
- `apply_program` 在工作副本上顺序执行全部步骤，可选探针按 `ProbeRule` 验收（`Equal` 前向逐位相等、`NonRegression` 失配不增加、`Improvement` 失配严格下降），生成绑定程序摘要、执行前后权重校验和、前向行为/失配见证和证书封签的证书；`Empirical` 程序必须有探针；验收通过才提交，`Exact` 策略可拒绝低级别程序并整体回滚。
- `Certificate::verify` 拒绝被篡改的证书字段（封签不一致）、过期权重摘要、与当前程序/权重不符、级别不符与见证不完整的证书。
- 测试：`tests/weight_program.rs` 覆盖 canonicalize `Exact` 证书与前向逐位不变、证书摘要/级别篡改、权重摘要过期、中间步骤越界回滚；新增 `tests/weight_program_semantic.rs` 覆盖 `ReadoutEdit` 的 `Local` 接受 / `Exact` 拒绝、Local 探针退化拒绝回滚、`LowRankGate` 的 `Empirical` 严格改善接受、无改善拒绝与无探针拒绝。
- `.github/lean-pending.txt` 登记 `weight_program.rs` 与 `weight_program/**` 为尚未 Lean 建模的 Rust 协议面；`scripts/module_budget_baseline.json` 登记拆分后的新文件并收紧主文件上限。
- Lean 侧新增 `lean/TritFormal/WSPWeightProgram.lean`：建模步骤/程序最弱证书级别、`CertificateLevel::satisfies`、默认验收策略、`probeOk`、新证书见证检查与 `apply_program` 的结果分类（`error` / `rejectedNone` / `rejectedSome` / `accepted`），并证 `accepted_implies_satisfies`、`accepted_implies_probeOk`、`accepted_implies_certificateOk`、`accepted_implies_applyOk` 与 `empirical_no_probe_rejected`。
- `WSPWeightProgram.lean` 同时建模 `ProgramReport` 的报告字段（是否生成/接受/提交/回滚/带证书）、`finalState` 终态选择、逐步骤 `applySteps` 与完整 `transactionModel`，证步骤失败保持原网、验收拒绝保持原网、验收通过提交候选网等 12 条性质。
- `WspVectors` 新增 WeightProgram 段共 41 条向量（级别 `satisfies` 9、程序最弱级别 7、默认策略 3、`apply_program` 验收与错误路径 22）与 WeightProgramTx 段 22 条报告/终态向量，分别由 `examples/lean_vectors/weight_program.rs`、`weight_program_tx.rs` 对 Rust 实跑结果生成；`.github/lean-scope.txt` 纳入 `weight_program.rs` / `weight_program/**`，`.github/lean-pending.txt` 移除对应未证明面条目。
