//! `truth.csv` 渲染：表头 + 每行 `code,变量值...,verdict`。
//!
//! 只在 `--no-csv` 关闭时调用；精确值仍由 `truth.tritbin` 承担。

use super::text;
use trit_core::value::Ternary;
pub(crate) fn truth_csv(vars: &[String], values: &[Ternary]) -> String {
    let mut text = String::with_capacity(text::csv_capacity(vars.len(), values.len()));
    text.push_str("code,");
    for var in vars {
        text.push_str(var);
        text.push(',');
    }
    text.push_str("verdict\n");
    for (code, value) in values.iter().enumerate() {
        text::push_code(&mut text, code);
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
