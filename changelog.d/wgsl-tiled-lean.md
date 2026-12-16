### trit-gpu `main_tiled`：不依赖 PTX 的 WGSL 源级 Lean 证明与源对齐门

`WgslWord` 证明字级 popcount 双轨点积 = 32 位 trit 逐位乘积求和；
`WgslTiled` 建模 `crates/trit-gpu/src/matmul.wgsl` 的 16×16 分块内核，证出
`row < m && col < n` 时线程累加值等于打包三值点积、共享槽位单射且所有索引在界内，
并显式记录 `FitBounds`（u32 不回绕）假设。`WgslTiledSource` 冻结 `main_tiled`
源片段，`scripts/wgsl_lean_align.py` 在 CI 逐字比对，改动 WGSL 即红；同时把
`main_tiled` 的 `select` 装载改为显式 guard 分支，消除尾块对缓冲的 eager 越界读。
边界停在 WGSL 源级受限子集：Naga/驱动翻译不在证明内，不声称 NVIDIA 机器码级保证。
