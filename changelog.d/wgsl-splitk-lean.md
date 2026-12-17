### trit-gpu `main_splitk`：Split-K 内核的 WGSL 源级 Lean 模型

新增 `lean/TritFormal/WgslSplitK.lean` 与冻结源 `WgslSplitKSource.lean`，覆盖
`matmul.wgsl` 的 `main_splitk`：
- 建模 `SLICES = 4` 的 `words_per_slice` 切片、8-word chunk 累加与显式 guard 装载，
  证明 `sliceThreadSum_eq_range` / `sliceThreadSum_eq_block`（slice 部分和等于零填充
  块上的点积和）；
- 证明 `splitk_cover` / `splitk_disjoint`（四切片无重叠覆盖 `[0, p.words)`），并在
  `RailsDisjoint` 前提下证明 `splitkTotal_eq_specDot`：四路部分和的整数加法汇总
  （`atomicAdd` 数学语义）等于 `specDot`；
- 将 `scripts/wgsl_lean_align.py` 扩展为同时冻结/核对从 `const SLICES: u32 = 4u;`
  到 `main_splitk` 结束的片段，自测 13/13。

边界：`atomicAdd` 只按整数加法建模（不建模执行顺序/输出清零）；`RailsDisjoint` 仍是
打包器宿主不变量；模型不覆盖 Naga/驱动翻译与真实 GPU 执行。
