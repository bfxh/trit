### Added（radix-tune：倾斜/重复分布排序与稀疏/压缩 trie 对照）

- `benchmarks/radix-tune` 新增 `dist` 模式（`sort_dist_bench.rs`）：在 `uniform` / `few16` / `hot80` / `sorted` / `reverse` / `equal` 六种 u32 分布上扫 bits 1..=16 与 `sort_unstable` 基线，尺寸 16K–64M；补分布形状单测。
- 新增 `sparse` 模式（`sparse_trie.rs` + `trie_compare.rs`）：同轮对照固定扇出 dense k=4/k=8、ART（4-bit nibble、Node4/Node16 + 路径压缩）与 Patricia（crit-bit 路径压缩）；新增 ART/Patricia 单测，`--release` 共 10 个单测通过。
- 全表在 Xeon 8457C（L3 97.5 MiB/核）上重测并更新 `docs/research/RADIX-TUNING.md` 与 `benchmarks/radix-tune/README.md`：均匀排序默认 11 bit（4K–64M 相对 std 1.37–1.98×）；重复/倾斜/有序分布上 std 仍更快（few16/hot80 快 1.19–2.8×，sorted/equal 快 19–33×），仅 ≥262K 严格逆序 radix 胜 1.4–1.8×；固定 trie 默认 k=4；1M 键上 ART 查询 78.61 ns 反超 dense4 83.63 ns，内存 19.66 MB vs 245.9 MB、建树 159.9 ms vs 429.9 ms，Patricia 16 B/key 但查询 235.76 ns 最慢。
