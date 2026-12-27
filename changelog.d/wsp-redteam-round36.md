### Fixed（wspace：第三十六轮红队 R151–R154 MCP HTTP 响应写出总期限、隐藏层对齐累计工作量护栏、模式集合排序预处理护栏与检查点分片状态自洽校验）

- 新增 `cli/cli_mcp/http/respond.rs`：`respond_within` 为响应头、空行与响应体共享同一 `Instant` 截止时间，每次写前按剩余预算设置写超时，总期限耗尽返回 `TimedOut`，慢读客户端不能靠逐次写超时长期占用线程；`http.rs` 的 `respond` 接入该模块（R151）。
- 新增 `merge/guard/total.rs::check`：`merge::align` 在克隆 `other` 后、逐层对齐前按 `隐藏层数 × 总权重面积 + Σ(隐藏层 rows²×(cols+1))` 估算累计工作量，超过 `MAX_ALIGN_WORK = 100_000_000` 返回含“累计工作量”和“超过上限”的 `Error::Wire`（R152）。
- 新增 `scale/guard/setup.rs::check`：`validate_patterns` 在模式集合克隆与 `sort_by_key` 前按 `分段总数 × (2×排序层数 + 1)` 估算预处理工作量，超 `MAX_SCALE_WORK = 5_000_000` 返回 `Error::Wire`（R153）。
- 新增 `wire/compose/checkpoint/check_state.rs::check`：检查点 JSON 要求 `shard=0` 时空起点（entries=0、head=GENESIS、oracles 为空），`shard>0` 时 `entries >= shard`；同步调整既有检查点夹具与对齐断言（R154）。
- 新增 `tests/redteam_round36.rs`（3 条集成回归）与 `respond.rs` 单元回归；红队目标测试 152 → 155（target 157 → 160）。`scripts/mutants/trit-wspace.json` 565 → 569 条（新增 4 条逐条 caught，旧对齐比较量变异迁移至累计护栏）。`http/respond.rs`、`merge/guard/total.rs`、`scale/guard/setup.rs`、`wire/compose/checkpoint/check_state.rs` 与 `tests/redteam_round36.rs` 由 `module_budget.py --update` 登记（2835 文件全部有上限），`http.rs`（293 → 273）同步收紧。本轮无 Lean 模型/向量改动，上述路径均不在 `.github/lean-scope.txt`。
