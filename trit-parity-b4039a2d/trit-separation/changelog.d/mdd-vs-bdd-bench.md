### Added（`trit-mdd`：三值原生 MDD vs 双轨 BDD 对撞基准）

- 新增 `crates/trit-mdd/benches/vs_bdd.rs`（`[[bench]] harness = false`，dev-deps `trit-bdd` + `trit-bench`）：同一批 `Expr`、Kleene 语义、首次出现变量序下，量 `trit-mdd` radix-3 / radix-9 的从根可达节点数 vs `trit-bdd` 双导轨 BDD（合法域 ∧ `expr = True`，`quantify_bdd_with` 空量化口径）的节点数，并用 `trit_bench::Bench` 15 轮交错报中位耗时。
- 读数与负结果进 `docs/research/MDD-VS-BDD.md`：30 个三值族读数里 27 个 `mdd_nodes ≤ bdd_nodes`（`implies_chain n=12` 23 vs 58、`or_chain n=12` 23 vs 37、`and_chain` 23 vs 26）；radix-9 再把节点砍半（`and_chain n=12` 11）。负结果：`equiv_chain n≥8` 双轨 BDD 节点反而更少（48 vs 53）；二值域对照里 `trit-bdd` 只建 `t` 导轨、耗时反超 MDD（17 vs 28 µs）；n≤12 没量到 `3^n` vs `4^n` 的指数墙。
- 时间差含实现成熟度（MDD 侧记忆化 + 哈希 cons，`trit-bdd` 编码器逐门真值表展开无子树记忆化），已写进文档「读法」的第 3 条，不作为基数结论。
