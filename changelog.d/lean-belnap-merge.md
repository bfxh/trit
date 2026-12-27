### Formal（Lean 锚点：Belnap 四值格律与多源合并）

- 新增 `lean/TritFormal/BelnapMerge.lean`（零 Mathlib，`TritFormal.lean` 引入）：
  补全 `B4` 的 `band` / `bor` 幂等律、`consensus` / `gullibility` 的结合 / 交换 /
  幂等 / 吸收 / 分配律与阈值表；定义 `mergeTruth` / `mergeKnowledge`（对应
  `trit-belnap` 的 `merge_truth` / `merge_knowledge`），用 `mergeTruth_perm` /
  `mergeKnowledge_perm` 证来源重排不变性，并在声明只取 `N/F/T` 的前提下证
  `mergeTruth_eq_T_iff`（出现 `T`）与 `mergeKnowledge_eq_T_iff`（非空全 `T`）。
- 新增单元格模型 `mergeCellTruth` / `mergeCellKnowledge` / `mergeCellDecision`：
  `mergeCellTruth_{agreed,conflicted,undetermined}_iff` 刻画真序下唯一一致值 /
  多个不同非空值 / 全 `NULL`；`mergeCellKnowledge_agreed_iff` 与
  `mergeCellKnowledge_not_conflicted` 证知识序仅在全非空一致时保留、永不冲突；
  `candidateState_{truth,knowledge}_eq_T_iff` 把候选状态接到观测序列；
  `proofTriple_BelnapMerge_negative` 比对 `mergeTruth [T,F]` 与
  `mergeKnowledge [T,F]`。
- Rust 锚点：`crates/trit-belnap/tests/lean_merge_anchor.rs` 穷举四值格律、3 元
  排列不变性与 `T` 判定边界；`crates/trit-clean/tests/lean_merge_anchor.rs` 穷举
  0–3 个观测（`NULL/1/2`）核对 `merge_cell` 两种策略的决策分类与知识序永不冲突。
- `lean/README.md` §6.29 记录定理表与边界：模型层，不建模 `Value` 排序/去重实现
  细节、冲突值列表内容、`merge_tables` 的 schema/行校验与报告计数，不是 Rust
  实现级 refinement 证明。
