### Proof coverage for trit-ops `bench.rs` / `interval.rs` / `gemv.rs`

- 新增 `BenchSpec` / `BenchRefines`：建模 `to_f16` 位域截断与下溢/上溢边界、Q4_0 nibble 打包与空块、`ternary_weights` 的 xorshift64 状态转移、7 内核轮转与轮数下限；绑定 `lean_bench_anchor.rs`。
- 新增 `IntervalSpec` / `IntervalRefines`：建模区间构造、`finish` 先加宽再有限闸、四则/sqrt 的 Empty/除零/负定义域规则、包含与子集、`widen_down`/`widen_up` 位模式分支；绑定 `lean_interval_anchor.rs`。
- 新增 `GemvSpec` / `GemvRefines`：建模阈值常量、`autoKernel` 自动选核与 rail/tryte 分派、每行存储尺寸、`encodeChunk` 合法上界、`splitMap` 拆表与查表等价；绑定 `lean_gemv_anchor.rs`。
- 登记引擎证明矩阵（44 项，0 pending）、反向变异（89 条）、公理审计（42 个文件）与 `.github/lean-pending.txt`（剩 8 条）；同步 `docs/engineering/{LEAN,VERIFICATION,ENGINE-PROOF-MATRIX}.md` 与 `docs/README.md`。
