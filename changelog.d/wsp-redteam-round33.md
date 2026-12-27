### Fixed（wspace：第三十三轮红队 R139–R142 失配见证限流语义、safetensors 保留元数据名、delta trim 校验与 MCP 缩放选择器互斥）

- `Evaluation::mismatches_value` 与 `wire::mismatches_value` 将 `limit=0` 解释为全量失配见证（`0=全部`），修复 MCP `wsp_verify` 与公开 wire 入口在 `limit=0` 时返回空 `items` 且 `truncated=true` 的语义冲突，默认 `limit=32` 的截断行为不变（R139）。
- `safetensors::write_tensors` 将保留元数据键 `__metadata__` 与重名张量一并拒绝，返回含张量名的 `Error::External` 且不创建目标文件，避免写出自产但不自收的 safetensors 文件（R140）。
- `delta::diff_weights` 在构造层与扫描前校验 `trim` 有限且位于 `[0, 1]`，`NaN` / `±∞` / `-0.1` / `1.1` 返回含 `trim` 的 `Error::Wire`，不再静默回落 `1.0` 或 `clamp` 改写参数（R141）。
- MCP `wsp_task_scale` 的缩放选择器互斥检查改为按原始参数统计 `lambda` / `lambdas` / `layer_lambdas` / `row_lambdas` / `block_lambdas` 与 `row_lambdas_map` / `block_lambdas_map` / `row_lambdas_patterns` / `block_lambdas_patterns` 共九项，任意两项同时出现返回含“只能给一个”的错误，与 CLI 校验对齐（R142）。
- 新增 `tests/redteam_round33.rs`（R139–R142），红队测试 141 → 145（target 146 → 150）；`scripts/mutants/trit-wspace.json` 545 → 550 条（新增 5 条逐条 caught，并更新旧 safetensors 重名变异锚点）。`tests/redteam_round33.rs` 由 `module_budget.py --update` 登记（2816 文件全部有上限），`delta.rs` 与 `mcp/mcp_task.rs` 同步收紧。本轮无 Lean 模型/向量改动，上述路径均不在 `.github/lean-scope.txt`。
