### Fixed（wspace：第十八轮红队 R71–R74 分片 oracle 内存放大、人工索引行块公式、WSPM vector 契约与 safetensors 数据区覆盖）

- `parse_shard` 不再先 `.clone()` 整份 `oracles` 数组，改用 `get_mut("oracles")…take()` 移出数组，并在逐项 `check_logged_oracle` 之前检查 `MAX_SHARD_ORACLES`，消除超限分片头的拒绝前内存放大（R71）。
- 新增 `wsp2/geom_blocks.rs`：手工构造的 `BlockIndex` 行块表必须满足 `row_start < row_end` 与写侧 `trits_offset` / `trits_len` 精确公式，堵住零行块与错位行块绕过 `read_guard::layer` 的路径（R72）；同步 Lean `Wsp2Geom` 的 `blockFormulaOk`、`blocksOk`、`BlocksChain` 与 `blocksOk_formula_sound`，新增两条几何向量并重生成 `WspVectors`。
- 新增 `wspm/guard.rs`：`vector=true` 只允许 `rows == 1`，`wspm::pack` 经 `single_layer(net, vector, name)`、`wspm::unpack` 在元数据与解码后双端校验；同时用 `usize::try_from` 加固 entry 的 rows/cols 解析（R73）。
- 新增 `safetensors/layout.rs`：`parse_header` 要求张量 `data_offsets` 排序后无重叠、无前导间隙且恰好覆盖整个数据区，拒绝隐藏尾部字节；shape 维度与 offsets 改 `usize::try_from`（R74）。
- 新增 `tests/redteam_round18.rs`（R71–R74），红队测试 73 → 77；`scripts/mutants/trit-wspace.json` 436 条（新增 8 条逐条 caught），`module_budget_baseline.json` 登记 5 个新文件，`docs/security/WSP-REDTEAM-STACK.md` 与 `WSP-HANDOFF.md` 同步。
