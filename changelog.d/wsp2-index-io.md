### Added（wspace：WSP2 索引流式读取 Lean 模型与向量对拍）

- 新增 `lean/TritFormal/WSP2IndexIO.lean`，建模 `BlockIndex::read_layer_io` / `read_rows_io`、`check_source_io`、`read_at` / `read_f32s_at`、`Layer::with_scales` 与 `with_bias_f32` 重建，并区分整层读取按 `bias_f32_offset` 与局部行按 `has_bias_f32` 的附加语义；证明 `checkSourceIO_eq_checkSource`、`readRowsIO_full_eq_readLayerIO`。
- 新增 `crates/trit-wspace/examples/lean_vectors/index_io.rs`：24 条 `IOCase`，覆盖整层/整层行/块内/跨块/前缀、坏源/坏校验和/坏 trit/非法 scale/非有限 `bias_f32` 及 `has_bias_f32` 与偏移不一致的边角路径；`WspVectors.lean` 的 `Wsp2IndexIOVectors` 段以 `index_io_agree` 逐例 `decide`。
- `.github/lean-pending.txt` 移除 `wsp2/index.rs` 与 `wsp2/index_io.rs`，`.github/lean-scope.txt` 纳入两文件。
