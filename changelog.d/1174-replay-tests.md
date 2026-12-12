### Tests（重放测试扩面：orch/eval/graph/ops/vm 100+ 条新用例，并移植 claim 尾斜杠修复）

- `crates/trit-orch/tests/claim_edges.rs`（17 条）：尾斜杠 scope 仍覆盖子路径、前缀邻居不算覆盖、`..`/绝对路径/超长路径一律拒绝。这条同时补上了 `claim/core.rs` 的 `covers_exact`：先 `trim_end_matches('/')` 再判前缀，否则 `crates/a/` 锁不住 `crates/a/src/lib.rs`，两张互不冲突的锁能同时开出来。
- `crates/trit-orch/tests/plan_matrix.rs`（12 条）：空 id、重复 id、重复依赖、未知依赖、自依赖、两节点环、菱形不算环、长链保序、空计划合法。
- `crates/trit-orch/tests/lifecycle.rs`（231 行）、`crates/trit-eval/tests/eval_semantics.rs`（18 条）、`crates/trit-graph/tests/graph_props.rs`（27 条）、`crates/trit-ops/tests/ops_numeric.rs`（29 条）、`crates/trit-machines/src/vm.rs`（169 行不变量）。
- 适配 main 现行 API：`loss/predict/probabilities`、`quantize`/`quantize_with_report` 的 `Result` 返回；`TaskSpec` 的 `epoch` 改为 `policy`；空栈 `Halt` 按现行口径判截断（不再报 Unknown）。
- 验证：`cargo test -p trit-orch -p trit-machines -p trit-eval -p trit-graph -p trit-ops --no-fail-fast` 全绿。
