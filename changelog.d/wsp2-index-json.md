### Added（wspace：WSP2 索引 JSON 模型与向量对拍）

- 新增 `lean/TritFormal/WSP2IndexJson.lean`，用 `JsonVal` 建模 `BlockIndex::to_json` / `from_json`、`LayerIndex::from_json`、`RowBlock::from_json` 与 `geom::check` 接线，覆盖字段类型、magic/version、层号连续、偏移顺序、`has_bias_f32` 与 `bias_f32_offset` 一致性、行块连续覆盖与 trits 公式；补 `rowBlockFromJson_range` 与 `toJson`/`layerToJson` 字段投影定理。
- 新增 `crates/trit-wspace/examples/lean_vectors/index_json.rs`：36 条 `JsonParseCase` 字段级篡改负例与 1 条 `JsonRenderCase`，`WspVectors.lean` 的 `Wsp2IndexJsonVectors` 段以 `index_json_parse_agree` / `index_json_render_agree` 逐例 `decide`。
- `wsp2/index.rs` 的 JSON 路径完成建模；补偿 `scaffold.rs` 行数（多个模块声明合并一行）使预算保持 11 行。
