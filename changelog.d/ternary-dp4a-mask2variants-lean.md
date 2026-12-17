### trit-gpu ternary / DP4A / Mask2 实验变体：源级 Lean 证明补齐

在既有分块 / Mask2 / O23 / SplitK 证明之上，新增三个源级模型与冻结源：

- `WgslTernary`：`ternaryWord_eq_wordDot` / `naiveWord_eq_wordDot` 证明两条归约路径
  在任意双导轨位模式下等于 `wordDot`；`treeFold_sum` 证明 8 层共享树归约等于 256 槽
  求和；`threadTotal_eq_sum` / `ternaryTotal_eq_sum` / `ternaryMain_eq_spec` /
  `naiveTotal_eq_spec` 覆盖 `256*grid` 步长循环的覆盖性与入口总和。
- `WgslDp4a`：`i8x4Dot_zero_left/right`、256 槽装载分解/单射/读槽界、
  `dp4aThreadSum_eq_spec`（有效输出格的 8-word 分段累加等于 int8 点积规格）与
  `Dp4aSafety` / `dp4a_safety` 安全包。
- `WgslMask2Variants`：四条算术路径 `Raw4`/`Union2`/`Hot2`/`Staged2` 均等于
  `wordDot`；`colmap` 列映射界内与单射、clamp 读界、`stripe_lds8` 1024 槽地址界与
  单射、`reuse` split 覆盖/不交/不回绕、`burst` scalar/vec4 索引一致，以及
  `ColmapSafety` / `StripeLdsSafety` / `ReuseSplitSafety` 三个安全包。
- `scripts/wgsl_lean_align.py` 新增冻结 `ternary.wgsl`、`dp4a.wgsl` 与 `matmul/mask2/`
  下 8 个静态文件，自测 26/26。

边界：源级受限子集模型，不覆盖 Naga/驱动翻译、真实 GPU 执行、共享内存硬件内存序与
atomic 并发顺序；Rust 侧模板渲染由 Rust 测试覆盖。
