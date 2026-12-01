//! 产物文本的共用小工具：十进制写入与查表单元格。
use trit_core::value::Ternary;

/// 把 `code` 的十进制写进字节缓冲，避免每行一次 `format!/to_string` 分配。
pub(super) fn push_code(out: &mut Vec<u8>, mut code: usize) {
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
    out.extend_from_slice(&buf[cursor..]);
}

pub(super) fn lookup_cell(value: Ternary) -> &'static [u8] {
    match value {
        Ternary::False => b" -1,",
        Ternary::Unknown => b"  0,",
        Ternary::True => b"  1,",
    }
}
