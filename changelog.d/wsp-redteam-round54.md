### Fixed（wspace：第五十四轮红队 R217–R221 任务参数与缩放数组早检、MCP 参数零拷贝与校验路径延迟构造）

- `scale.rs::combine_tasks` 把全部 λ 的有限性检查移到 `scaled` / `weights` 分配与首次 `scale_task` 之前；MCP `wsp_task_combine` 与 CLI `task-combine` 在加载 base / 任务文件前解析 `tasks` / `lambdas`、检查数量一致与 λ 有限性，非有限 λ 与长度不一致不再先解析整网（R217）。
- `mcp/mcp_task/scale.rs` 的 `precheck` 支持在加载 base / tuned 前检查标量 `lambda` 有限性、`lambdas` 数组数量上限 256 并提前物化小数组，同时保持原有“任务缩放 λ 扫描数量 ... 超过上限 256”与 `InvalidLambda` 错误文本；`layer_lambdas` / `row_lambdas` / `block_lambdas` 先按原始 JSON 数组长度核对再转换 `Vec<f32>`（R218）。
- `Mcp::dispatch` 改为借用请求 `params`，`tools_call` 仅在 `verify=exact` 注入 `require_after` 时克隆参数，未知工具 / 未知方法 / 参数校验拒绝路径不再深拷贝整份 `params` / `arguments`（R219）。
- MCP schema 校验器新增 `mcp/validate/value/lazy.rs::revalidate`：数组合法元素先用父路径校验，零违规时不再逐项 `format!` 路径字符串；只有出现违规时才以精确路径重跑，错误路径格式与既有违规列表保持原样（R220）。
- CLI `task-scale` 拆到 `cli/cli_task/cli_task_scale.rs`，并把 λ 选项解析、选择器互斥检查、`--block-size` 缺省 / 零值校验与 map / patterns 文件读取移到加载 base / tuned / oracle 之前，选项错误不再先读入整网文件（R221）。
- 新增 `tests/redteam_round54.rs`（5 条集成回归，红队 `--list` 212 → 217 条，`tests/groups/redteam.rs` 保持 9 行）；`scripts/mutants/trit-wspace.json` 652 → 664 条，新增 12 条变异逐条 caught，既有 16 条相关变异锚点随拆分迁移并复核 caught。`scripts/module_budget_baseline.json` 登记 7 个新文件（2918 → 2925 文件全部有上限、debt=0），`cli_task.rs`（588 → 213）、`mcp_task/scale.rs`（353 → 285）、`mcp_task/combine.rs`（48 → 39）、`validate/value.rs`（277 → 259）与 `mcp.rs`（590 → 589）同步收紧。本轮无 Lean `.lean` 改动，改动路径不在 `.github/lean-scope.txt` 证明域，Lean 门禁复核既有模型与向量。
