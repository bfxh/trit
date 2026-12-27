### Fixed（wspace：第五十七轮红队 R234–R240 写工具 oracle/选择器前置、任务数上限与数值数组物化、分片互斥顺序与 DARE 零丢弃克隆）

- 新增 `mcp/mcp_edit/guard.rs::oracle`，统一先解析 oracle 并检查 `require_before` / `require_after` 无 oracle 门禁；`wsp_patch`、`wsp_rebase`、`wsp_transplant` 均在 `mc.load` / `mc.load_key` 前调用，`rebase` 的 `rejected` 路径也不再跳过畸形 oracle 与缺失 oracle 门禁（R234）。
- 新增 `mcp/mcp_task/scale/maps.rs::parse`：`wsp_task_scale` 在装载 base / tuned 前预解析 `row_lambdas_map` / `block_lambdas_map` / `row_lambdas_patterns` / `block_lambdas_patterns` 与可选 oracle，非法映射键与畸形 oracle 不再先装大工件（R235）。
- `task_guard.rs` 拆出 `check_count`：`wsp_task_merge` 与 `wsp_task_combine` 在装载 base 前拒绝超过 1024 条任务，`check_batch` 的累计工作量估算继续在装载后执行，错误文本保持原样（R236）。
- `wsp_task_combine` 的 `lambdas` 在 `Vec<f32>` 分配前先比较与 `tasks` 数量；新增 `mcp/mcp_task/weights.rs::parse` 让 `wsp_task_merge` 的 `weights` 先比长度再分配，并在装载 base 前按 `f32` 校验有限非负（`1e308` 转 `inf` 直接报 `第 0 个任务的权重 inf 必须是有限非负数`）（R237）。
- `wsp_audit_shards` 把 `manifest` / `checkpoint` 互斥检查与 checkpoint 解析前移到 `shards` 字符串克隆之前，大分片文本不再在互斥错误前整段复制（R238）。
- `task_merge/dare.rs::sparse_after_vote` 改为消费合并后的 owned `Net`：`rate == 0` 直接返回不再 `clone()`，`rate > 0` 才借用做 DARE 与 bias 复制，消除零丢弃合并路径的整网分配放大（R239）。
- 新增 `mcp/mcp_task/tune_options.rs::parse`：`wsp_task_merge` 的 `tune_rounds` / `tune_metric` / `tune_grid` / `tune_with_dare` 在装载 base 与任务向量前解析并校验网格非有限 / 非负 / 空网格，畸形调权参数不再先装载大工件（R240）。
- 新增 `tests/redteam_round57.rs`（7 条集成回归，红队 `--list` 227 → 234 条）；`scripts/mutants/trit-wspace.json` 683 → 695 条，新增 12 条变异逐条 caught，既有 19 条相关变异锚点迁移并复核 caught。`scripts/module_budget_baseline.json` 登记 5 个新文件（2940 → 2945 文件全部有上限，debt=0）并收紧 `mcp_edit.rs`（141 → 139）、`mcp_task.rs`（203 → 155）、`mcp_task/combine.rs`（39 → 33）、`mcp_task/combine/args.rs`（23 → 22）与 `mcp_task/scale.rs`（285 → 266），`scripts/god_object_surface.json` 登记新类型 `Maps`（4）与 `Options`（6）；本轮无 Lean `.lean` 改动，改动路径不在 `.github/lean-scope.txt` 证明域，Lean 门禁复核既有模型与向量。
