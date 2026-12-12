//! `look` / `style` 的 CSV 单元格编码与回归（#1000）。
//!
//! 一律按 RFC 4180 加双引号并把内部 `"` 写成 `""`，避免文件名里的逗号、
//! 引号、换行破坏列/行结构；再对 `= + - @` 等公式起始字符前置 `'`，
//! 防止 Excel / LibreOffice 把文件名当公式执行（CWE-1236）。

/// 编码一个字符串单元格：先中和公式起始字符，再按 RFC 4180 引用。
pub(super) fn field(value: &str) -> String {
    // 表格软件可能先吞掉前导空白再判断公式，所以按 trim 后的首字符判定。
    let first = value
        .trim_start_matches([' ', '\t', '\r', '\n'])
        .chars()
        .next();
    let mut out = String::with_capacity(value.len() + 3);
    out.push('"');
    if matches!(first, Some('=' | '+' | '-' | '@')) {
        out.push('\'');
    }
    for ch in value.chars() {
        if ch == '"' {
            out.push('"');
        }
        out.push(ch);
    }
    out.push('"');
    out
}

#[cfg(test)]
mod tests {
    use std::path::{Path, PathBuf};

    use super::super::{look_cmd, style_cmd};
    use super::field;

    #[test]
    fn formula_starters_are_neutralized() {
        assert_eq!(field("=1+1"), "\"'=1+1\"");
        assert_eq!(field("+1"), "\"'+1\"");
        assert_eq!(field("-2+3"), "\"'-2+3\"");
        assert_eq!(field("@SUM(A1)"), "\"'@SUM(A1)\"");
        assert_eq!(field("\t=1+1"), "\"'\t=1+1\"");
        assert_eq!(field("  =HYPERLINK()"), "\"'  =HYPERLINK()\"");
    }

    #[test]
    fn commas_quotes_and_newlines_stay_in_one_cell() {
        assert_eq!(field("a,b"), "\"a,b\"");
        assert_eq!(field("a\"b"), "\"a\"\"b\"");
        assert_eq!(field("a\nb"), "\"a\nb\"");
        assert_eq!(field("a\r\nb"), "\"a\r\nb\"");
    }

    #[test]
    fn ordinary_names_are_only_quoted() {
        assert_eq!(field("wood.png"), "\"wood.png\"");
        assert_eq!(field("\u{4f4e}\u{6d77}"), "\"\u{4f4e}\u{6d77}\"");
    }

    fn temp_dir(tag: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!("trit-look-csv-{}-{tag}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    fn png(dir: &Path, stem: &str) -> PathBuf {
        let path = dir.join(format!("{stem}.png"));
        trit_parts::data::write_rgb(&path, 4, 4, &[0.5; 48]).unwrap();
        path
    }

    fn parse_csv(text: &str) -> Vec<Vec<String>> {
        let mut rows = Vec::new();
        let mut row = Vec::new();
        let mut cell = String::new();
        let mut quoted = false;
        let mut chars = text.chars().peekable();
        while let Some(ch) = chars.next() {
            match ch {
                '"' if quoted && chars.peek() == Some(&'"') => {
                    cell.push('"');
                    chars.next();
                }
                '"' => quoted = !quoted,
                ',' if !quoted => row.push(std::mem::take(&mut cell)),
                '\n' if !quoted => {
                    row.push(std::mem::take(&mut cell));
                    rows.push(std::mem::take(&mut row));
                }
                '\r' if !quoted => {}
                _ => cell.push(ch),
            }
        }
        if !cell.is_empty() || !row.is_empty() {
            row.push(cell);
            rows.push(row);
        }
        rows
    }

    fn read_csv(path: &Path) -> Vec<Vec<String>> {
        parse_csv(&std::fs::read_to_string(path).unwrap())
    }

    fn argv(cmd: &str, input: &Path, out: &Path) -> Vec<String> {
        vec![
            cmd.to_string(),
            input.display().to_string(),
            "--out".to_string(),
            out.display().to_string(),
        ]
    }

    #[test]
    fn look_neutralizes_formula_and_keeps_commas() {
        let dir = temp_dir("look");
        let formula = png(&dir, "=1+1");
        let comma = png(&dir, "a,b");

        let formula_out = dir.join("look-formula.csv");
        look_cmd(&argv("look", &formula, &formula_out));
        let formula_rows = read_csv(&formula_out);
        assert_eq!(formula_rows[0].len(), 21, "表头列数：{:?}", formula_rows[0]);
        let formula_row = formula_rows
            .iter()
            .find(|r| r.first().is_some_and(|v| v == "'=1+1"))
            .expect("公式文件名应被中和为单列");
        assert_eq!(formula_row.len(), 21);

        let comma_out = dir.join("look-comma.csv");
        look_cmd(&argv("look", &comma, &comma_out));
        let comma_row = read_csv(&comma_out)
            .into_iter()
            .find(|r| r.first().is_some_and(|v| v == "a,b"))
            .expect("逗号文件名应保持单列");
        assert_eq!(comma_row.len(), 21);
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn style_neutralizes_formula_in_name_column() {
        let dir = temp_dir("style");
        let formula = png(&dir, "=1+1");
        let comma = png(&dir, "a,b");

        let formula_out = dir.join("style-formula.csv");
        style_cmd(&argv("style", &formula, &formula_out));
        let formula_rows = read_csv(&formula_out);
        assert_eq!(formula_rows[0].len(), 8, "表头列数：{:?}", formula_rows[0]);
        let formula_row = formula_rows
            .iter()
            .find(|r| r.get(1).is_some_and(|v| v == "'=1+1"))
            .expect("style 第二列应被中和");
        assert_eq!(formula_row.len(), 8);
        assert_eq!(formula_row[0], "A");

        let comma_out = dir.join("style-comma.csv");
        style_cmd(&argv("style", &comma, &comma_out));
        let comma_row = read_csv(&comma_out)
            .into_iter()
            .find(|r| r.get(1).is_some_and(|v| v == "a,b"))
            .expect("逗号文件名应保持单列");
        assert_eq!(comma_row.len(), 8);
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
