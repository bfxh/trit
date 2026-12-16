//! JSON 字符串的 O(1) UTF-8 单字符解码（#790）。

/// 从当前字节起解一个 UTF-8 字符，只验证该字符覆盖的字节，不重扫剩余输入。
pub(super) fn next_char(bytes: &[u8]) -> Result<(char, usize), &'static str> {
    let first = *bytes.first().ok_or("字符串未闭合")?;
    let width = match first {
        0x00..=0x7f => 1,
        0xc2..=0xdf => 2,
        0xe0..=0xef => 3,
        0xf0..=0xf4 => 4,
        _ => return Err("字符串不是 UTF-8"),
    };
    let chunk = bytes.get(..width).ok_or("字符串不是 UTF-8")?;
    let text = std::str::from_utf8(chunk).map_err(|_| "字符串不是 UTF-8")?;
    let character = text.chars().next().ok_or("字符串不是 UTF-8")?;
    Ok((character, width))
}
