### Fixed（wspace：第五十六轮红队 R227–R233 补丁校验顺序、克隆消除、行数组上限、分类护栏、oracle 前置与 HTTP 生命周期）

- `ops::apply_patch` 拆入 `ops/apply.rs` 并由 `ops.rs` 重导出：先检查 require-oracle 门禁并校验补丁，再克隆整网；无 oracle 分支改走 `Patch::apply_validated`，越界补丁不再先复制大网络（R227）。
- 新增 `ops::apply_patch_ref` 借用入口；MCP `wsp_apply_candidate` / `wsp_rebase` / `wsp_transplant` / `wsp_dare_drop` 改用借用补丁应用，去掉校验 / 应用前无条件 `Patch::clone`，候选日志路径直接移动原补丁（R228）。
- 新增 `mcp/mcp_edit/rows.rs::parse`：`wsp_transplant` 在物化 `Vec<usize>` 前按最小每行成本 3 限制 `rows` 行数不超过 `transplant::guard::max_rows()`（1,666,666），超限行数组不再先分配十几 MiB 行向量（R229）。
- `eval::evaluate` 与 `wire::classification_value` 在 `oracle.outputs_of(net)` 前先做 `check_arch` 与类别数 1024 上限检查，非法类别数不再先跑完整评估（R230）。
- MCP `wsp_verify` / `wsp_repair` / `wsp_propose` / `wsp_explain` / `wsp_probe` / `wsp_localize` 将 `required_oracle` 移到 `load` 前，畸形 oracle 不再先解析大工件（R231）。
- 新增 `cli/cli_mcp/http/serve/accept.rs`：accept 的资源耗尽错误（Unix `12 / 23 / 24 / 105`、Windows `8 / 14 / 10014 / 10024 / 10055`）按瞬时错误短暂退避后继续监听，不再终止服务（R232）。
- `parse_head` 对缺少 `Content-Length` 的 `POST` 请求返回 HTTP 411，与既有 `Transfer-Encoding` 拒绝口径一致（R233）。
- 新增 `tests/redteam_round56.rs`（5 条集成回归）与 `cli/cli_mcp/http_round56_tests.rs`（2 条 lib 回归，红队 `--list` 222 → 227 条，lib 121 → 123 条）；`scripts/mutants/trit-wspace.json` 674 → 683 条，新增 9 条变异逐条 caught，既有 7 条相关变异锚点迁移并复核 caught。`scripts/module_budget_baseline.json` 登记 5 个新文件（2935 → 2940 文件全部有上限、debt=0），`scripts/god_object_surface.json` 登记新公开类型 `ops/apply.rs::type::PatchOutcome`（职责面 4），`ops.rs`（82 → 29）、`mcp/mcp_edit.rs`（148 → 141）、`cli/cli_mcp/http/request/head.rs`（73 → 72）、`cli/cli_mcp/http/serve.rs`（68 → 63）与 `wire/mod.rs`（690 → 689）同步收紧。本轮无 Lean `.lean` 改动，改动路径不在 `.github/lean-scope.txt` 证明域，Lean 门禁复核既有模型与向量。
