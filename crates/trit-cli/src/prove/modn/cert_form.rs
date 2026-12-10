//! `--check` 人读输出里的表形态：摘要还是完整项表，各多少项。

use serde_json::Value;

/// 单模的 `lhs` 是一张表，多模是按模数排成的数组：取第一张表的项数。
pub(super) fn note(certificate: &Value) -> String {
    let lhs = &certificate["lhs"];
    let multi = certificate["kind"].as_str() == Some("modn-multi");
    let count = match (multi, lhs) {
        (true, Value::Array(tables)) => tables.first().and_then(per_table),
        (false, table) => per_table(table),
        _ => None,
    };
    let form = if certificate["tables"].as_str() == Some("sha256") {
        "摘要表"
    } else {
        "完整表"
    };
    match count {
        Some(count) => format!("{form} {count} 项"),
        None => form.to_string(),
    }
}

/// 摘要写成 `项数:十六进制`，完整表就是项数组。
fn per_table(item: &Value) -> Option<u64> {
    match item {
        Value::String(text) => text.split_once(':')?.0.parse().ok(),
        Value::Array(terms) => Some(terms.len() as u64),
        _ => None,
    }
}
