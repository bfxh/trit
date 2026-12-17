### trit-gpu 剩余 2×2 WGSL 变体：`main_tiled2v` / `main_tiled2w16` 的源级 Lean 模型

新增 `lean/TritFormal/WgslTiled2VW16.lean` 与冻结源 `WgslTiled2VW16Source.lean`：
- `wideTiles` / `wideLoadWord` / `wideChunkDot` / `wideThreadSum` 参数化段宽，
  `wideThreadSum_eq_specDot` 证明任意 `width > 0` 下有效输出格累加值 = `specDot`；
- `tiled2v_thread_correct`（8-word 段、vec2 双平面）与 `tiled2w16_thread_correct`
  （16-word 段、256 槽）覆盖 2×2 输出映射，无需 `RailsDisjoint`；
- 补 `slotDivMod` / `loadSlot_decomp` / 读槽与装载槽界，以及 `Tiled2VW16Safety`；
- `scripts/wgsl_lean_align.py` 扩展冻结/核对两段源码，自测 16/16。

边界：WGSL 源级受限子集模型，不覆盖 Naga/驱动翻译与真实 GPU 执行。
