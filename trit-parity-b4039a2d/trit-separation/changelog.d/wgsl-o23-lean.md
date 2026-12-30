### trit-gpu `main_tiled2o3` / `main_tiled2o2`：3-popc / 2-popc 点积的 WGSL 源级 Lean 模型

新增 `lean/TritFormal/WgslO23.lean` 与冻结源 `WgslO23Source.lean`，覆盖
`matmul.wgsl` 的 `main_tiled2o3`（3-popc）和 `main_tiled2o2`（2-popc）：
- 证明 `wordDot3_eq_wordDot`（需每个有效输入字双导轨不交叠 `pos &&& neg = 0`）
  与 `wordDot2_eq_wordDot`（对任意输入成立），并接到 `WgslTiled.threadSum`；
- 证明 `tiled2o3_thread_correct`（`RailsDisjoint` 前提）与
  `tiled2o2_thread_correct`（无额外前提），每个有效输出格累加值 = `specDot`；
- 将 `scripts/wgsl_lean_align.py` 扩展为同时冻结/核对从 `var<workgroup> o3_ap`
  到 `main_tiled2o2` 结束的连续片段（含 `dot_word_2popc`），自测 11/11。

边界：RailsDisjoint 是打包器必须维持的宿主不变量；模型仍不覆盖 Naga/驱动翻译与
真实 GPU 执行。
