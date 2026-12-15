### Formal（Lean 锚点：trit-immune 同步合并的收敛性）

- 新增 `lean/TritFormal/SyncMerge.lean`（零 Mathlib，`TritFormal.lean` 引入，
  lean 证明域内自动触发 lean job）：把 `crates/trit-immune/src/sync.rs::merge_with_bases`
  第 1 步「按戳去重 → 按 HLC 全序出规范日志」做成模型层证明——`put` 先来者赢、
  `lookup_put_same` / `lookup_put_ne`、`sorted_put` / `nodup_put`、
  `lookup_foldl_put` / `lookup_collect`。
- 收敛性主定理 `collect_eq_of_mem_iff` / `collect_perm`：同一批日志项无论副本顺序
  （`List.Perm`）如何，只要同戳载荷一致（`Agree`），`collect` 输出逐条相同；`mem_collect_iff`
  给出不丢不重；`merge_comm` / `merge_idem` / `merge_assoc` 是规范合并的交换（`Agree` 下）/
  幂等 / 结合。
- 命名空间分桶模型：`index_key_preserves`（桶键=副本标号时两桶互不相扰）与
  `writer_key_overwrites` / `writer_key_loses`（桶键=写者 id 时同写者 id 的副本互相覆盖），
  即 #1456（审计 F39-2）修的那类撞桶的模型版。
- 边界：模型层证明，不建模 DAG 重放、本地 id 改写与隔离区；不声称为 Rust 实现级 refinement。
