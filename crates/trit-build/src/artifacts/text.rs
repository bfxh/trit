//! 产物文本的共用小工具：CSV 容量估计、十进制写入与查表单元格。
use trit_core::value::Ternary;

/// 把 `code` 的十进制写进缓冲区，避免每行一次 `format!/to_string` 分配。
pub(super) fn push_code(text: &mut String, mut code: usize) {
    let mut buf = [b'0'; 20];
    let mut cursor = buf.len();
    loop {
        cursor -= 1;
        buf[cursor] = b'0' + (code % 10) as u8;
        code /= 10;
        if code == 0 {
            break;
        }
    }
    text.push_str(std::str::from_utf8(&buf[cursor..]).expect("十进制数字一定是 ASCII"));
}

/// 12 变量时每行约 37 B；按行宽给足容量，避免 19 MB 文本中途扩容。
pub(super) fn csv_capacity(vars: usize, values: usize) -> usize {
    let row_hint = vars.saturating_mul(2).saturating_add(16);
    values.saturating_mul(row_hint).saturating_add(vars + 16)
}

pub(super) fn lookup_cell(value: Ternary) -> &'static str {
    match value {
        Ternary::False => " -1,",
        Ternary::Unknown => "  0,",
        Ternary::True => "  1,",
    }
}
