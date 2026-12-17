### Added（wspace：`Program` / `Script` 控制流 Lean 模型与向量对拍）

- 新增 `lean/TritFormal/WSPProgram.lean`：建模 `Program::run` 的前置读取/条件检查/补丁应用/后置检查/回滚报告（`ReportModel` / `ProgramFacts` / `ProgramRun` / `runProgram`），以及 `Script::run` 的 `step` / 原子与非原子 `sequence` / `when` 分支与 `readOk` 错误传播（`ScriptModel` / `ScriptReportModel` / `ScriptRun` / `runScript` / `runSequenceLoop`）；证前置阻断、应用错误、后置失败回滚、成功提交、脚本错误不恢复原子快照、原子回滚/非原子保留状态、分支各路径及报告 `failed` 语义等定理。
- 新增 `crates/trit-wspace/examples/lean_vectors/program.rs`：用真实 `Net` / `Oracle` / `Patch` / `Program` / `Script` 实跑生成 7 条 `ProgramRunCase` 与 10 条 `ScriptRunCase`（含 `apply` 错误、读取错误、原子回滚、非原子保留、嵌套序列、`when` 分支与分支内错误、原子序列错误不回滚）；`WspVectors.lean` 新增 `ProgramVectors` 段与 `program_run_agree` / `script_run_agree` 逐例 `decide`。
- `.github/lean-scope.txt` 纳入 `crates/trit-wspace/src/program.rs`，`.github/lean-pending.txt` 移除对应条目并更新模型说明；`scripts/module_budget_baseline.json` 登记 `examples/lean_vectors/program.rs`。
