### Fixed（wspace：第二十六轮红队 R109–R113 Empirical 策略绕过、清单形状与空链头、对齐比较放大、f32 偏置合并扫描、分片游标计数溢出）

- `weight_program::apply_program` 对 `LowRankGate` 等 `Empirical` 级程序强制使用 `ProbeRule::Improvement`，忽略策略里更弱的 `Equal` / `NonRegression`；`Certificate::verify` 同时要求 Empirical 证书的探针失配数严格下降，堵住“组合策略或伪造相等见证绕过严格改善”的路径（R109），并同步 Lean `WSPWeightProgram` 与 `WspVectors` 的 `effectiveRule` / `lossDeclined` / `empiricalNotImproved` 模型。
- `ShardManifest::from_value` 与 `verify_texts` 统一执行 `manifest/shape.rs::check`：校验版本号、`first_seq` 连续累加、分片条数合计（checked_add）与 `entries` 一致、最后一片 `head == manifest.head`，空清单要求 `head == GENESIS`，拒绝手工构造的非法链头与 JSON 形状伪造（R110）。
- `merge::align` 新增 `merge/guard.rs` 规模护栏，按 `rows² × (cols+1)` 估算贪心匹配比较量并在超过 `MAX_ALIGN_WORK = 100_000_000` 时返回 `Error::Wire`，避免大形状网络触发 O(rows²·cols) CPU 放大（R111）。
- `task_merge/bias.rs::merge_bias_f32` 为每个任务预建 `(layer, row) → Option<f32>` HashMap 索引，替换逐任务/逐行线性扫描，消除 O(rows × tasks × diff_entries) 二次方放大（R112）。
- `ShardCursor::push` 与 `verify_shard` 对分片计数和条目序号改用 `checked_add`，手工 `resume` 到 `usize::MAX` 后推入合法分片返回 `Error::Audit`，不再 debug panic / release 回绕（R113）。
- 新增 `tests/redteam_round26.rs`（R109–R113），红队测试 111 → 116；`scripts/mutants/trit-wspace.json` 499 → 507 条（新增 8 条逐条 caught），更新 `wspace-shard: 流式游标不推进分片号` 锚点，并把旧 `test:weight_program_semantic` / `test:weight_program_digest` / `test:plan_lean_probe` 变异目标归并到 `wspace_weights` / `wspace_plan` 分组、清单形状锚点迁到 `manifest/shape.rs`；`module_budget_baseline.json` 登记 `src/manifest/shape.rs`、`src/merge/guard.rs`、`tests/redteam_round26.rs`。
