### Fixed（wspace：第五十三轮红队 R212–R216 公开 ops 参数校验前置、MCP HTTP 生命周期与 DARE / task_scale 参数校验顺序）

- `ops.rs` 把 `require_before` / `require_after` 与 `oracle` 的检查移到 `net.clone()` 前：无 oracle 的 require 调用立刻返回 `Error::Audit`，不再先克隆整网；R212 用计数全局分配器断言拒绝路径分配小于 64 KiB。
- 新增 `cli/cli_mcp/http/serve.rs` 并迁入 `serve_on`：`transient(error)` 仅对 `Interrupted` / `ConnectionAborted` / `ConnectionReset` 继续接受循环，其他 accept 错误保持 `"accept 失败：{error}"`；新增 `serve_incoming` 便于注入瞬时错误迭代器与 handler 做回归（R213）。
- `serve.rs` 以 `LiveGuard(Arc<AtomicUsize>)` 的 `Drop` 归还连接槽：spawn 闭包用 `let _slot = slot;` 持有 guard，handler panic unwind、提前返回、`configure_stream` 失败与 spawn 失败都释放槽位，去掉 spawn 失败分支额外 `fetch_sub` 避免双减；R214 验证 limit=1 时首个 handler panic 后第二条连接仍被处理（R214）。
- `mcp/mcp_dare.rs` 先行解析 rate、seed、行 / 层 / 块选择器并做互斥检查，再取 `optional_oracle` 与 require-oracle 检查，通过后才加载 base / tuned 并执行 DARE；`apply_patch` 仍传原始 require 标志，文件保持 62 行上限（R215）。
- `wsp_task_scale` 与 `render_pattern` 拆到 `mcp/mcp_task/scale.rs`，`precheck` 在加载 base / tuned 前检查 9 项 λ 选择器互斥与块选择器缺 `block_size`；`block_size = 0` 由 inputSchema `minimum: 1` 在参数校验层提前拒绝；`mcp_task.rs` 518 → 203 行（R216）。
- 新增 `cli/cli_mcp/http_round53_tests.rs`（2 条 lib 单元回归）与 `tests/redteam_round53.rs`（3 条集成回归，红队 `--list` 209 → 212 条，lib 119 → 121 条）；`tests/groups/redteam.rs` 保持 9 行。`scripts/mutants/trit-wspace.json` 645 → 652 条，新增 7 条变异逐条 caught；8 条既有 MCP task_scale 变异锚点迁到 `scale.rs` 并重新 caught。`scripts/module_budget_baseline.json` 登记 4 个新文件（2914 → 2918 文件全部有上限、debt=0），`mcp_task.rs`（518 → 203）与 `http.rs`（258 → 232）同步收紧。本轮无 Lean `.lean` 改动，改动路径不在 `.github/lean-scope.txt` 证明域，Lean 门禁复核既有模型与向量。
