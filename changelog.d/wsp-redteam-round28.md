### Fixed（wspace：第二十八轮红队 R119–R122 验证集构造预检、WSPM 非规范标志与流式重放事务）

- `Oracle::boolean` / `Oracle::boolean_trit` 在分配行向量前经 `check_boolean_samples` 预检 `1 << n <= MAX_SAMPLES`，17–20 变量域不再先枚举最多 1,048,576 行再被 `Oracle::new` 拒绝（R119）。
- `wire::oracle_from_value` 显式 `inputs` / `outputs` 在 `parse_rows` 前按数组长度预检 `MAX_SAMPLES`，domain 分支在 `table.chars().collect()` 与展开行前预检 `base^vars` 样本数；超过上限返回含样本数与上限的 `Wire` 错误（R120）。
- `wspm::read_entry` 对 `vector` 字节改为严格匹配 `0` / `1`，拒绝 `2..=255` 的非规范容器字节，与 `pack` 写出口径及 `WSPM` 其它严格字段校验一致（R121）。
- `ShardReplay::push` 先在 `ShardCursor` / `ReplayState` 副本上完成分片推入与全部条目重放，全部成功后才提交游标与状态；条目 `before` / `after` / 行为指纹 / 计数错误不再留下“游标已推进、工件部分前进”的损坏状态（R122）。
- 新增 `tests/redteam_round28.rs`（R119–R122），红队测试 121 → 125（实际 target 126 → 130）；`scripts/mutants/trit-wspace.json` 514 → 522 条（新增 8 条逐条 caught，并更新 `wspace-shard: 流式重放不应用记录` 锚点）；`module_budget_baseline.json` 登记 `tests/redteam_round28.rs` 并收紧 `oracle.rs` / `wire/mod.rs` 上限。本轮无 Lean 模型/向量改动，上述路径均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有证明。
