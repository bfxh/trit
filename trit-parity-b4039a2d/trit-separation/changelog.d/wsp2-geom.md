### Added（wspace：WSP2 块索引区间几何 Lean 模型与向量对拍）

- 新增 `lean/TritFormal/WSP2Geom.lean`：建模 `wsp2/geom.rs` 的 64-bit `checked_mul` / `checked_add`、`blocksOk` 行块链、`checkLayer` 段长度/相接/层终点与行块覆盖校验、`noOverlap` 与 `check`；证明 `blocksOk_sound`、`checkLayer_sound`、`layersOk_sound`、`noOverlap_sound`、`check_sound`、`check_consecutive_nonoverlap`、`check_false_of_overlap` 等。
- 新增 `crates/trit-wspace/examples/lean_vectors/geom.rs`：真实 `to_wsp2` + `BlockIndex::scan` 构造两层索引，定向篡改生成 15 个 `GeomCase`（合法 / 层重叠 / 各段错位 / 行块缺口与越界 / 乘法溢出），由 `BlockIndex::from_json` 给出期望结果；`WspVectors.lean` 新增 `Wsp2GeomVectors` 段与 `geom_accept_agree` 逐例 `decide`。
- `.github/lean-scope.txt` 纳入 `crates/trit-wspace/src/wsp2/geom.rs`；`.github/lean-pending.txt` 将 `wsp2/**` 通配收窄为显式未证明子文件；`scripts/module_budget_baseline.json` 登记 `examples/lean_vectors/geom.rs`。
