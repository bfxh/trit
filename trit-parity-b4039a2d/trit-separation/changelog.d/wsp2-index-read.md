### Added（wspace：WSP2 索引随机读取 Lean 模型与向量对拍）

- 新增 `lean/TritFormal/WSP2IndexRead.lean`，建模 `BlockIndex::read_layer` / `read_rows` / `read_block_raw` / `read_rows_raw` / `check_source` / `into_layer` 的源检查、2-bit 解包、块内与跨块拼接以及 `with_scales` / `with_bias_f32` 重建校验，并证明 `buildLayer_fields` 与 `readRows_full_eq_readLayer`。
- 新增 `crates/trit-wspace/examples/lean_vectors/index_read.rs`：20 条 `ReadCase`（整层、整层行读取、块内/跨块/前缀、带 `bias_f32`、坏源/坏长度/坏 trit/非法 scale/非有限 bias_f32）逐字段对拍 Rust 实跑结果。
- `wsp2/index.rs` 的 `read_layer` / `read_rows` 路径已进入模型，JSON 解析仍在 `.github/lean-pending.txt`。
