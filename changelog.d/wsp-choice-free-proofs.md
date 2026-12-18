### Lean（WSP 补丁事务 / 差分 / edit DSL 证明全部 choice-free）

- `lean/TritFormal/WSPPatchTx.lean`：新增结构递归 `get` / `getD`、`set_getD_self`、
  `memCoord`（Bool 版成员判定）与 choice-free 的 `get_set_ne` / `get_set_self` /
  `memCoord_iff` / `dedup_cons_of_mem` 等辅助引理；`applyAux`、`patch_must_touch_diff*`、
  `breakPatch_*` 改用 `get` / `getD`，`dedup` 改用 Bool 条件，`dedup_coords_iff` /
  `dedup_coords_nodup` / `dedup_length_le` / `applyAux_dedup` / `exists_dedup_patch` 去掉
  `by_cases` 成员判定与 `omega` 的隐蔽依赖。
- `lean/TritFormal/WSPDiff.lean`：`apply_diffFrom` / `diff_spec` / `diffFrom_length_le` /
  `diffFrom_eq_nil_iff` / `diff_nil_iff` 去掉矛盾分支的 `simp at hlen` 与 `omega`，
  公差构造改用 `Nat.succ_ne_zero` 与构造性 Nat 归纳。
- `lean/TritFormal/WSPPatchDsl.lean`：`apply_write_same` 改用 `getD` / `set_getD_self`，
  `apply_write_get?_ne` 的 frame 改述为 `get` 读数；`apply_diffTo` /
  `xorRestoreRule_apply` 随 `WSPDiff` 去 choice。
- `#print axioms` 实测 `WSPPatchTx` / `WSPDiff` / `WSPPatchDsl` 全部 61 条定理只依赖
  `[propext]` / `[propext, Quot.sound]` 或无公理，无 `Classical.choice`。
- 新增 `scripts/lean_choice_free.py`（含正反例自测）并在 `lean.yml` 的
  `Build Lean proofs` 之后常驻检查，防回归；`self_update.py` 登记审面豁免理由，
  `test_surface_baseline.json` 登记脚本计数，README / WSP 研究文档同步更新。
