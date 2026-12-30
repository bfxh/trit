### trit-gpu Mask2：2-popc 内核的源级 Lean 证明

新增 `lean/TritFormal/WgslMask2.lean` 与冻结源 `WgslMask2Source.lean`：
- `mask2WordDot_eq_wordDot` 证明 `four()` 的 2-popc 恒等式对任意双导轨位模式成立，
  不依赖 `RailsDisjoint`；
- 证明 K32 `slot` / K16 `slot16` 的共享槽位单射、界内与 `BIAS` 偏置寻址；
- `mask2ThreadSum_eq_specDot` / `mask2S2Total_eq_specDot` 覆盖 `main_mask2`、
  `main_mask2_s2`、`main_mask2_k16`、`main_mask2_k16_s2` 四个入口及 S2 两片汇总；
- `mask2K32_safety` / `mask2K16_safety` 打包共享界、全局下标与 barrier 约束；
- `scripts/wgsl_lean_align.py` 冻结 `mask2.wgsl` 与 `mask2_k16.wgsl` 全文，自测 23/23。

边界：源级模型，不覆盖共享内存硬件内存序、`atomicAdd` 并发顺序、Naga/驱动翻译与真实 GPU；
S2 span 的 u32 不回绕要求 `p.words + 63 < 2^32`。
