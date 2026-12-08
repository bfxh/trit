//! CLI 的 WSP 容器名选择。

/// `huffman` 优先于 `rle`，都没有时 WSP2。
#[must_use]
pub fn pack_format(huffman: bool, rle: bool) -> &'static str {
    match (huffman, rle) {
        (true, _) => "wsp4",
        (_, true) => "wsp3",
        _ => "wsp2",
    }
}
