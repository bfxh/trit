### Formal（Lean 锚点：BDD / MDD 的 apply / eval 语义）

- 新增 `lean/TritFormal/TritBDD.lean`（零 Mathlib，`TritFormal.lean` 引入）：
  对 `crates/trit-bdd/src/function.rs` 的规范 OBDD 构造与 `mk` 约简做模型层证明。
  `Tree n` 是剩余 `n` 个布尔变量的有序二叉决策树（`leaf` / `node` / `skip`），
  `norm` 是余因子规范形；`norm_eq_iff` 与 `canonical_unique` 证同一布尔函数在
  固定变量序下只有一棵规范树；`applyAux` 按层取余因子后 `mk` 合并，
  `eval_apply` / `apply_eq_norm` / `isCanonical_apply` 证 apply 算的是逐点运算
  且输出规范形；`apply_diff_eq_constFalse_iff` 证差集为常量 false ⇔ 逐点相等。
- 新增 `lean/TritFormal/TritMDDApply.lean`：在 `TritMDD.Tree` 上补齐 `apply` 语义，
  对应 `crates/trit-mdd/src/mdd.rs::apply_rec` 的逐层余因子分解 + `mk` 约简。
  `eval_cof` / `eval_apply` / `apply_eq_norm` / `isCanonical_apply` 证 apply 正确性；
  `apply_diff_eq_constFalse_iff` 与 `apply_diff_self_eq_constFalse` 证 `BinOp::Diff`
  的差集判等语义。
- Rust 锚点：`crates/trit-bdd/tests/lean_model_anchor.rs` 核对规范 OBDD 节点数；
  `crates/trit-mdd/tests/lean_apply_anchor.rs` 核对 `BinOp::Diff` 的逐点求值、
  `TERM_FALSE` 判等与反例路径。
- `lean/README.md` §6.28 记录定理表与边界：模型层，不建模节点编号 / 哈希表 /
  引用计数 / 预算 / 记忆化 / radix-9 打包，也不是 Rust 实现级 refinement 证明。
