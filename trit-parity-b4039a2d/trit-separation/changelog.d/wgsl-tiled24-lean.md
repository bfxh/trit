### trit-gpu `main_tiled2` / `main_tiled4`：WGSL 源级 Lean 模型与冻结源对齐

`WgslTiled24` 把 `crates/trit-gpu/src/matmul.wgsl` 的 2×2 与 4×4 寄存器阻塞内核
纳入与 `main_tiled` 同口径的源级模型：证明共享槽位映射 `tileSlot` 单射且落入
144/288 数组界内、两个内核每个有效输出格的累加值等于打包三值点积 `specDot`，
并记录 `FitBounds` 与 tile 基址 `+31` 不溢出假设。`WgslTiled24Source` 冻结两个入口
的源片段，`scripts/wgsl_lean_align.py` 同时核对三份冻结源；`main_tiled2` /
`main_tiled4` 的 `select` 装载改为显式 guard，消除尾行/尾块 eager 越界读。
边界仍是 WGSL 源级受限子集：Naga/驱动翻译和真实 GPU 执行不在证明内。
