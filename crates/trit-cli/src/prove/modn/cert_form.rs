//! `--check` 的输出里的表形态：摘要还是完整项表，各多少项。

use serde_json::Value;

pub(crate) fn tables(certificate: &Value) -> &'static str {
    ["full", "sha256"][(certificate["tables"].as_str() == Some("sha256")) as usize]
}

/// 表形态的说明与项数：单模是一张表，多模按模数排，取第一张。
pub(crate) fn note(certificate: &Value) -> String {
    let form = ["完整表", "摘要表"][(tables(certificate) == "sha256") as usize];
    match items(certificate) {
        Some(count) => format!("{form} {count} 项"),
        None => form.to_string(),
    }
}
pub(crate) fn items(certificate: &Value) -> Option<u64> {
    let lhs = &certificate["lhs"];
    let multi = certificate["kind"].as_str() == Some("modn-multi");
    match (multi, lhs) {
        (true, Value::Array(tables)) => tables.first().and_then(per_table),
        (false, table) => per_table(table),
        _ => None,
    }
}
fn per_table(item: &Value) -> Option<u64> {
    match item {
        Value::String(text) => text.split_once(':')?.0.parse().ok(),
        Value::Array(terms) => Some(terms.len() as u64),
        _ => None,
    }
}
