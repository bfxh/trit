### Fixed（wspace：第五十九轮红队 R248–R250 MCP / CLI 非有限 λ 与 HTTP Host / 单值安全头校验前置）

- 新增 `scale/selectors/lambda.rs`：统一把所有 JSON 数字 / λ 选择器转成 f32 后检查 `is_finite()`，非有限值在装载 base / tuned 前返回 `InvalidLambda`（`任务向量缩放系数 ... 必须是有限数`）；`selectors/maps.rs` 与 `selectors/patterns.rs` 改调该 helper，`1e300` 不再等到缩放阶段才拒绝（R248）。
- 新增 `mcp/mcp_task/scale/array.rs` 与 `precheck.rs` 接入：`wsp_task_scale` 的 `layer_lambdas` / `row_lambdas` / `block_lambdas` 逐项检查数字与 f32 有限性，且不预先物化 `Vec<f32>`；`mcp/mcp_task/scale/maps.rs` 新增 `object` 辅助校验，四类 map / patterns 值不是 JSON 对象时返回 `... 需要 JSON 对象` 而非静默当作缺省后装载大工件；新增 `scale/scale_tests.rs` 单测覆盖 handler 防御路径（R248）。
- 新增 `cli/cli_task/cli_task_scale_lambda.rs`：CLI `task-scale` / `task-combine` 的标量 `--lambda`、层 / 行 / 块 λ 列表、map / patterns 文件值与 `--lambdas` 全部在装载 base / tuned / 任务网前检查有限性，拒绝 `NaN`、`inf` 与 `1e39` 溢出（R249）。
- 新增 `cli/cli_mcp/http/request/headers.rs`：MCP HTTP 请求头要求至少一个 Host、拒绝空 Host，并对 `Host` / `Origin` / `Content-Type` / `Mcp-Session-Id` / `Mcp-Protocol-Version` 等单值安全头拒绝重复（大小写不敏感），仍允许 `X-Trace` 等可重复普通头；`head.rs` 接入逐行与收尾检查（R250）。
- 修复 R214 回归测试固定 120ms 等待的时序 flake：测试从 `http_round53_tests.rs` 迁到 `http_round59_tests.rs`，改为真实监听连接上的确定性重试，验证 panic 后连接槽归还。
- 新增 `tests/redteam_round59.rs`（2 条集成回归，红队 `--list` 241 → 243 条，lib 125 → 127 条）；`scripts/mutants/trit-wspace.json` 707 → 717 条，新增 10 条变异逐条 caught，3 条旧锚点迁移并复核 caught；`scripts/module_budget_baseline.json` 登记 7 个新文件（2955 → 2962 文件全部有上限，debt=0）并收紧 `http_round53_tests.rs`、`cli_task_scale.rs`、`scale/precheck.rs`、`scale/selectors.rs`。本轮无 Lean `.lean` 改动，改动路径不在 `.github/lean-scope.txt` 证明域，Lean 门禁复核既有模型与向量。
