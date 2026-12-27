### trit-core GF(3) 双位平面接口 Lean 规格与 refinement

- 新增 `TritFormal.Spec.F3Mod3Spec` 与 `TritFormal.F3Mod3Refines`，为
  `crates/trit-core/src/f3.rs` 的 `TriVec::sum_mod3` / `TriVec::dot_mod3`
  建模双位平面 `List Word64` 字级 popcount 计算，并证明其等于逐字逐 bit 的
  GF(3) 数字和 / 乘积点积，覆盖 `unknowns` 缺失、越界零字与三值余数映射。
- 新增矩阵条目 `trit-core-f3-mod3`（矩阵 32 项、0 pending）与
  `crates/trit-core/tests/core_f3_mod3_anchor.rs` 代码级锚点；把
  `crates/trit-core/src/f3.rs` 纳入 `.github/lean-scope.txt`。
- 规格反向变异扩到 61 条、choice-free 目标扩到 30 个证明模块；同步
  `docs/engineering/{LEAN,VERIFICATION,ENGINE-PROOF-MATRIX}.md` 与 `docs/README.md`。
