### Added（wspace：WSP2 块索引扫描 Lean 模型与向量对拍）

- 新增 `lean/TritFormal/WSP2Scan.lean`，建模 `BlockIndex::scan` 的 header/版本/校验和/层数/每层段长度校验与 `build_blocks` 的 64 行切块，并证明行块覆盖与扫描层数等结构性质。
- 新增 `crates/trit-wspace/examples/lean_vectors/scan.rs`：20 条 `ScanCase`（4 条合法、16 条拒绝）逐字段对拍 `BlockIndex::scan`。
- `wsp2/index.rs` 的扫描路径已进入模型，`read_layer` / `read_rows` / JSON 解析仍在 `.github/lean-pending.txt`。
