//! 按“列宽”移除行首空白，但返回合法 UTF-8 字节边界；tab 记 4 列、只占 1 字节。

pub(super) fn strip(line: &str, cols: usize) -> &str {
    let mut width = 0usize;
    for (index, ch) in line.char_indices() {
        if !matches!(ch, ' ' | '\t') || width >= cols {
            return &line[index..];
        }
        width += if ch == '\t' { 4 } else { 1 };
    }
    ""
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn tab_is_four_columns_but_one_byte() {
        assert_eq!(strip("\t", 2), "");
        assert_eq!(strip("\t中", 2), "中");
        assert_eq!(strip("  x", 2), "x");
        assert_eq!(strip(" \t中", 2), "中");
    }
}
