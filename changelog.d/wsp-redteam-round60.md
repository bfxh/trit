### Fixed（wspace：第六十轮红队 R252–R255 HTTP JSON 预检、选择器截断、wire edits 上限与 align 初始克隆计数）

- 新增 `cli/cli_mcp/http/batch/guard.rs`：在 `serde_json::from_slice` 前无分配扫描请求体，顶层数组逗号数达到 64 即拒绝 65 条以上批次（复用 `... 超过上限 64` 错误体），并统计 JSON 结构节点数，超过 `MAX_JSON_NODES = 1_000_000` 返回 HTTP 413 与 `JSON 节点数 {nodes} 超过上限 1000000`；`http.rs::post` 接入 `batch::precheck`，挡住短元素大数组在解析成 `Value` 时放大十余倍（R252）。
- 新增 `scale/selectors/label.rs` 与 `scale/selectors/maps/parse.rs`：选择器错误回显统一截断到 80 个 Unicode 字符并加 `…`，分段数检查改为 `split(':').take(arity + 1).count()` 后再构造小 `Vec`，超长键不再先物化巨大分段表或把完整键写进错误响应；行/块映射解析迁入 `maps/parse.rs`，`maps.rs` 保留薄重导出层（R253）。
- 新增 `wire/limit.rs`：`patch_from_value` 与 `patch_from_candidate` 在分配输出向量前限制 `edits` 数量不超过 `MAX_EDITS = 1_000_000`，超限返回 `补丁 edits 数量 {count} 超过上限 1000000`，`Vec::with_capacity(edits.len())` 改为 `Vec::new()` 以拒绝未校验 JSON 数组长度驱动的预分配（R254）。
- `merge/guard/total.rs` 的累计工作量改为按 `hidden + 1` 次整网克隆计费，覆盖 `merge::align` 先克隆 `other` 再逐隐藏层 `permute_rows` 的初始克隆成本（R255）。
- 新增 `cli/cli_mcp/http_round60_tests.rs`（1 条 lib 回归）与 `tests/redteam_round60.rs`（3 条集成回归，红队 243 → 246 条，lib 127 → 128 条）；`scripts/mutants/trit-wspace.json` 717 → 726 条，新增 9 条变异逐条 caught，8 条旧锚点随实现迁移并复核 caught；`scripts/module_budget_baseline.json` 登记 6 个新文件（2963 → 2969 文件全部有上限，debt=0）并收紧 `http/batch.rs`、`merge/guard/total.rs`、`scale/selectors/maps.rs`。本轮无 Lean `.lean` 改动，改动路径不在 `.github/lean-scope.txt` 证明域，Lean 门禁复核既有模型与向量。
