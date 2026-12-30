### Formal（Lean 锚点：三值决策图规范形）

- 新增 `lean/TritFormal/TritMDD.lean`（零 Mathlib，`TritFormal.lean` 引入）：
  对 `crates/trit-mdd/src/mdd.rs` 的 radix-3 决策图与 `mk` 的「小孩全同抹掉该层」
  约简规则做模型层证明。`Tree n` 是剩余 `n` 个 trit 变量的有序三叉决策树
  （`leaf` / 三叉 `node` / `skip`），`Tree.eval` 读回三值，`norm` 是按余因子的
  规范形。
- `eval_norm` 证规范形语义正确；`norm_eq_iff` 证规范形刻画函数
  （`norm f = norm g ↔ ∀ x, f x = g x`）；`norm_node_self` 是 `mk` 的
  约简规则（三个孩子全同 ⇒ 退到 `skip`）；`canonical_unique` 证唯一性：
  同一语义的两棵规范树相等（固定变量序下只有一棵规范三叉决策树）。
  另有结构版：`Reduced`（`n ≥ 1` 根不为裸 `leaf`、`node` 三个孩子不全同）满足
  `reduced_norm`（`norm` 输出约简）与 `reduced_unique`（约简树由语义唯一决定）。
- 计数边界：`fullLeaves_eq`（满三叉树 `n` 层 `3^n` 个叶子）、
  `three_pow_lt_four_pow`（`n > 0 ⇒ 3^n < 4^n`）、`invalidCodes_pos`
  （双轨 `4^n − 3^n` 个非法码字）与 `two_trit_level`（一层两个 trit 的
  层基数 9 与两层 radix-3 状态数相同）。
- 边界：模型层；不建模哈希 cons / 节点编号 / 预算 / `apply` 记忆化，
  不是 Rust 实现级 refinement 证明。
