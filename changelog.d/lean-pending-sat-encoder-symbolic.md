### Proof coverage for trit-sat `encoder.rs` / `symbolic.rs`

- 新增 `EncoderSpec` / `EncoderRefines`：建模 dual-rail 编码器的互斥与三值语义、二值快速路径子句、任意一元/二元真值表逐行精确性、`assert_unequal`/`assert_equal`、初始状态/计数与 8 个 `encoding_size` 规模锚点；绑定 `lean_encoder_anchor.rs`。
- 新增 `SymbolicSpec` / `SymbolicRefines`：建模模型解码、`satisfiable` / `premise_counterexample` 追加约束、`assumptions` 假设文字固定、`MonotoneDown` 下的对偶最小化循环与结果形状；绑定 `lean_symbolic_anchor.rs`。
- 登记引擎证明矩阵（46 项，0 pending）、反向变异（93 条）、公理审计（44 个文件）与 `.github/lean-pending.txt`（剩 6 条）；同步 `docs/engineering/{LEAN,VERIFICATION,ENGINE-PROOF-MATRIX}.md` 与 `docs/README.md`。
