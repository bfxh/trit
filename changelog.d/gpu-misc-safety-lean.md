### trit-gpu float / wf32 / texture / f32-matmul：源级 Lean 证明补齐

在关键点积内核证明之上，冻结剩余 11 个 WGSL 源文件并新增四个源级安全模型：

- `WgslFloat`：`float.wgsl` 的 256×16384 步长循环与 8 层共享树归约索引界，
  `floatLoop_index_lt` / `floatLoop_access_lt` / `floatTree_read_lt` /
  `floatTreeOffsets_*` / `FloatSafety`。
- `WgslWf32`：`matmul_wf32` 的 `row/col`、A/B/输出下标；`matmul_wf32_transpose`
  的 stride 分解与 `dst -> src` 映射；`matmul_wf32_tiled` 的 144 槽 `btile`、
  `lid` 行列、B 索引与移位界；`matmul_wf32_reg4` 的 `ceil(n/4)` 分组、四列
  尾部 clamp、A/B/输出下标与 `Wf32Reg4Safety`。
- `WgslTexture`：`texture.wgsl` 的 expand5/6、`pow3Loop`、trit 数字、texel
  索引与字节偏移界，`packRGB_lt_2p32`，以及 sampler 的 clamp/mod/mirror
  wrap 结果恒落在 `[0, n)`（`wrapIndex_range` / `sampler_safety`）。
- `WgslMatmulF`：`matmul_f32.wgsl` 六个内核与 `matmul_f16.wgsl` 的共享槽
  swizzle 界、K 段向量/标量回退局部索引界、全局 A/B 扁平下标界与输出下标界，
  含 `main_tiled` 尾段 256 标量区与 `main_tiled2k8` / `4k32` 分组装载界。
- `scripts/wgsl_lean_align.py` 新增冻结上述 11 个 WGSL 文件，自测 27/27。

边界：源级受限子集模型；不覆盖 f32/f16 舍入与 fma、Naga/驱动翻译、真实 GPU
执行、共享内存硬件内存序与 barrier 物理语义；u32 算术不回绕由各 `*Fit` 前提给出。
