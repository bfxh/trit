//! `truth.csv` 渲染：表头 + 每行 `code,变量值...,verdict`。
//!
//! 只在 `--no-csv` 关闭时调用；精确值仍由 `truth.tritbin` 承担。

use trit_core::value::Ternary;

/// 把 `code` 的十进制写进缓冲区，避免每行一次 `format!/to_string` 分配。
fn push_code(text: &mut String, mut code: usize) {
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

pub(crate) fn truth_csv(vars: &[String], values: &[Ternary]) -> String {
    // 12 变量时每行约 37 B；按行宽给足容量，避免 19 MB 文本中途扩容。
    let row_hint = vars.len().saturating_mul(2).saturating_add(16);
    let mut text = String::with_capacity(
        values
            .len()
            .saturating_mul(row_hint)
            .saturating_add(vars.len() + 16),
    );
    text.push_str("code,");
    for var in vars {
        text.push_str(var);
        text.push(',');
    }
    text.push_str("verdict\n");
    for (code, value) in values.iter().enumerate() {
        push_code(&mut text, code);
        text.push(',');
        let mut rest = code;
        for _ in vars {
            let digit = rest % 3;
            rest /= 3;
            text.push_str(match digit {
                0 => "-1",
                1 => "0",
                _ => "1",
            });
            text.push(',');
        }
        text.push_str(match value {
            Ternary::False => "-1",
            Ternary::Unknown => "0",
            _ => "1",
        });
        text.push('\n');
    }
    text
}
