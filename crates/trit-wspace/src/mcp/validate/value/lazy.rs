//! 校验器路径构造与延迟精确路径复查（从 `value.rs` 拆出，避免合法数组逐项分配路径）。

use serde_json::Value;

use super::{Violation, validate_value};

pub(super) fn revalidate(
    path: &str,
    exact: impl FnOnce() -> String,
    schema: &Value,
    value: &Value,
    violations: &mut Vec<Violation>,
    depth: usize,
) {
    let before = violations.len();
    validate_value(path, schema, value, violations, depth);
    if violations.len() > before {
        violations.truncate(before);
        validate_value(&exact(), schema, value, violations, depth);
    }
}

pub(super) fn compact(value: &Value) -> String {
    let text = serde_json::to_string(value).unwrap_or_default();
    if text.chars().count() > 32 {
        let mut short: String = text.chars().take(30).collect();
        short.push('…');
        short
    } else {
        text
    }
}

pub(super) fn join(path: &str, name: &str) -> String {
    if path.is_empty() {
        name.to_string()
    } else {
        format!("{path}.{name}")
    }
}

pub(super) fn display_path(path: &str) -> String {
    if path.is_empty() {
        "arguments".to_string()
    } else {
        path.to_string()
    }
}
