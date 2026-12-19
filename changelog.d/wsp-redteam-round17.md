### Fixed（wspace：第十七轮红队 R67–R70 WSP2 索引锚定、WSP4 分配上限与位流尾随、分片清单逐片元数据）

- 新增 `wsp2/anchor.rs`：`BlockIndex::from_json` 不再只做 `geom::check`，还要求首层偏移 7、层头长度合法、层间连续且末层终点对齐尾部校验和；`check_source` 与 `check_source_io` 分别核对内存/流式源文件的 magic、版本、层数及各层真实层头；`read_guard::layer` 读取前同样执行布局锚定（R67）。
- `huffman_decode` 拆到 `wsp4/huffman.rs`，在解码前拒绝 `raw_len > MAX_RAW_BYTES`（256 MiB），堵住相对 bit 长度护栏带来的约 8 倍内存放大（R68）。
- `huffman_decode` 解满符号后校验位流无尾随字节、末字节低位填充为零；空码表分支仅允许 `raw_len == 0` 且恰好 256 字节最小容器，拒绝借 WSP4 夹带隐藏数据（R69）。
- `ShardManifest::verify_texts` 拆到 `manifest/verify.rs`，逐片核对 `shard` 序号、`first_seq` 连续性、条数累计与文本首个非空行 JSON 头字段，不再只验证摘要之和、总条数与末片链头（R70）。
- 同步 Lean `WSP2IndexRead` / `WSP2IndexIO`：新增 `checkLayout` / `layerAccess` / `checkSourceHeader` 建模 R67 的索引与源文件头锚定，四个 `inconsistent_*` 向量期望更新为 `none`，并重生成 `WspVectors.lean`。
- 新增 `tests/redteam_round17.rs`（R67–R70），红队测试 73 条，`docs/security/WSP-REDTEAM-STACK.md` 与 `WSP-HANDOFF.md` 同步。
