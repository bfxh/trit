### trit-gpu 双导轨打包器：`RailsDisjoint` 的源级 Lean 证明

新增 `lean/TritFormal/WgslPack.lean` 与冻结源 `WgslPackSource.lean`：
- 把 `pack_dual_rail` / `pack_rows` / `pack_columns` 建模成 32 位字，证明逐位语义与
  `bit_packRowPos` / `bit_packColPos` 对齐；
- `packRow_disjoint` / `packCol_disjoint` 与 `packed_railsDisjoint` 证明打包输出满足
  `RailsDisjoint`，可直接消掉 `WgslO23` / `WgslSplitK` 的宿主不变量前提；
- `splitkTotal_packed_eq_specDot` 连接打包输入与 split-k 总和 = `specDot`；
- 补 `le_packWords_mul` / `wordIndex_lt` / 尾位 0 证明；`scripts/wgsl_lean_align.py`
  扩展冻结 Rust 四个源片段，自测 20/20。

边界：源级模型，不覆盖 Rust 编译器/运行时、Naga/驱动翻译与真实 GPU 执行。
