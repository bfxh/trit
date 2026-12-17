### Added（Lean 并发内存模型 + 全量 WGSL Naga 静态校验）

- 新增 `lean/TritFormal/WgslConcurrency.lean`：证明 barrier 分相下共享内存写入重排无关、`atomicAdd` 贡献顺序无关，并给出非原子丢更新/缺屏障读旧值反例与加固定理 `barrier_atomic_safe`；按三件套门禁登记 positive/negative/hardened。
- 扩展 `crates/trit-gpu/tests/wgsl_naga.rs`：默认无 GPU 特性下覆盖全部独立 WGSL、sampler/raster 拼接模块与 arith/colmap/reuse/stripe 生成变体，钉住入口/阶段/workgroup 尺寸，并增加损坏 WGSL 必被 Naga 拒绝的反例测试与 WGSL 文件全覆盖守卫。
- 抽出 `crates/trit-gpu/src/wgsl_sources.rs`（`matmul::mask2` 纯字符串渲染模块），供默认测试访问生成式 WGSL，不改变 GPU 特性下的模块路径。
