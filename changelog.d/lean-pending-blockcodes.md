### Lean 覆盖 trit-ops 块码模块（gf3/golay/golay_syn/ecc_packed）

- 新增隔离 Spec `BlockCodesSpec.lean` 与 `BlockCodesRefines.lean`，覆盖 GF(3) 标量、Hamming/ExtendedHamming、三元 Golay `[11,6,5]` 及双位平面打包 ECC 的 refinement 契约。
- 清理 `.github/lean-pending.txt` 最后 3 条路径（`ecc_packed.rs`、`gf3.rs`、`golay.rs`），并纳入 `golay_syn.rs`；矩阵增至 49 项覆盖、0 pending。
- 补入 2 条规格/证明反向变异、choice-free 审计目标与 Rust 锚点，文档计数同步更新。
