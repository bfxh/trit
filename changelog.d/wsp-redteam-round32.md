### Fixed（wspace：第三十二轮红队 R135–R138 学习提议行扫描护栏、MCP 引用解析安全、审计标志矛盾与打分器元数据校验）

- `analyze/work/guard.rs::prepare_learning` 把 `FeatureTable::extract` 对每个候选扫描整行 `cols` 的成本计入估算，公式改为 `4·样本数·参数量 + 2·候选数·(样本数 + 最大列数)`，拦截小样本大列网络（如 `[1,3000,1]`）借 `learned::propose` 绕过 1e8 计算量上限的 CPU 放大，同时保留小网正常出提议（R135）。
- `mcp/cache.rs::is_reference` 改为纯字节检查（`strip_prefix` 后校验 21 字节、冒号与 ASCII 十六进制），经 `wsp_read` 传入的 22 字节非 ASCII `artifact` 不再在 `raw[2..]` 字符中间切片 panic，而是返回 `isError=true`（R136）。
- 新增 `audit/flags.rs`，`AuditLog::record_with_oracle` 与 `parse_entry` 统一拒绝 `applied=false, rolled_back=true` 的矛盾条目，返回含 `applied=true` 提示的 `Error::Audit`；既有 `tests/tile_edit.rs` 回滚夹具同步改为语义一致的 `true, true`（R137）。
- 新增 `learned/model_check.rs`，`Scorer::from_json` 校验 `feature_names`（存在时必须与 `FEATURE_NAMES` 顺序一致）、`samples` / `epochs`（存在时必须是非负整数）与 `lr`（存在时必须是可转有限 f32 的数字），不再静默归零或接受错误特征顺序（R138）。
- 新增 `tests/redteam_round32.rs`（R135–R138），红队测试 137 → 141（target 142 → 146）；`scripts/mutants/trit-wspace.json` 540 → 545 条（新增 5 条逐条 caught）。`audit/flags.rs`、`learned/model_check.rs`、`tests/redteam_round32.rs` 由 `module_budget.py --update` 登记（2813 文件全部有上限），`audit.rs` 与 `learned.rs` 同步收紧。本轮无 Lean 模型/向量改动，`program/traits.rs` 保持既有 `WSPProgram.lean` 语义，上述路径均不在 `.github/lean-scope.txt`。
