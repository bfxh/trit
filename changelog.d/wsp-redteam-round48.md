### Fixed（wspace：第四十八轮红队 R194–R196 补丁事实位图去重、检查点恢复自洽校验与行探针惰性选行）

- `certify/facts.rs` 的 repeated 统计从逐坐标 `BTreeMap` 改为新增 `certify/facts/seen.rs::Seen`：对合法层内坐标按层延迟分配 trit / bias / scale 位图，层外或越界坐标落入稀疏 `HashSet`，保留原有 repeated / touched / noop 口径，同时把合法大 tile 的堆占用从按单元格节点降到层面积 / 8（R194）。
- `ShardReplay::resume` 改为返回 `Result<Self>`：先由新增 `shard/replay_resume.rs::replay` 调用 `resume::check` 校验公开 `Checkpoint` 的 shard / entries / head、计数与 oracle 表（`resume::check` 泛化为 `Borrow<Value>` 以同时接受 `Value` 与 `Arc<Value>`），通过后才构造 `ShardReplay`，拦住伪造计数经 `finish()` 直接产出不自洽报告；CLI / MCP 调用点同步传播 `Error`（R195）。
- `probe.rs::probe_with` 不再先构造全体 `all_rows` 坐标向量：新增 `probe/rows.rs` 提供 `count`、全量枚举与按层前缀偏移跳跃的 `uniform` 选行，`rows > budget` 的均匀抽样只分配选中行数量级的内存，保持原 `stride` / 选中行 / 排序结果（R196）。
- 新增 `tests/redteam_round48.rs`（3 条集成回归）并注册进 `tests/groups/redteam.rs`；红队 `--list` 195 → 198，lib 单元测试保持 116 条。`scripts/mutants/trit-wspace.json` 609 → 615 条，新增 6 条变异逐条 caught；既有 `wspace-mcp: 忽略检查点` 与 `wspace-checkpoint: resume 丢 oracle 表` 随实现更新锚点并重新 caught。`scripts/module_budget_baseline.json` 登记新文件并收紧变瘦文件，2890 文件全部有上限、debt=0。本轮无 Lean `.lean` 改动，新增文件不在 `.github/lean-scope.txt` 证明域，Lean 门禁复核既有模型与向量。
