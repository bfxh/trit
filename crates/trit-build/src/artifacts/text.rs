//! 产物文本的共用小工具：十进制写入与查表单元格。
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

pub(super) fn lookup_cell(value: Ternary) -> &'static str {
    match value {
        Ternary::False => " -1,",
        Ternary::Unknown => "  0,",
        Ternary::True => "  1,",
    }
}
