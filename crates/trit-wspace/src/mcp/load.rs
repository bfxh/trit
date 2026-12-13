//! mcp 的参数/路径装载（工作区根与只读装载在 `load/fsread.rs`）。

use serde_json::Value;

mod fsread;
use fsread::{confined, read_text};
pub(crate) use fsread::{is_wide_root, refuse_wide_default_root, set_root};

pub(super) fn read_log(raw: &str) -> Result<String, String> {
    if raw.trim().is_empty() {
        return Ok(String::new());
    }
    if raw.trim_start().starts_with('{') || raw.contains('\n') {
        Ok(raw.to_string())
    } else {
        read_text(&confined(raw)?)
    }
}

/// 读取 `artifact` 或 `path` 的原始文本（可能是 `wsp1`、文件路径或 `w:` 引用）。
pub(super) fn load_text(args: &Value) -> Result<String, String> {
    if let Some(raw) = args.get("artifact").and_then(Value::as_str) {
        return text_of(raw);
    }
    if let Some(path) = args.get("path").and_then(Value::as_str) {
        return read_text(&confined(path)?);
    }
    Err("需要 artifact（WSP1 文本 / 文件路径 / artifact_ref）或 path".into())
}

/// 读取指定键的原始文本（`base` / `tuned` / `a` / `b` 等）。
pub(super) fn load_key_text(args: &Value, key: &str) -> Result<String, String> {
    let raw = args
        .get(key)
        .and_then(Value::as_str)
        .ok_or_else(|| format!("需要 {key}"))?;
    text_of(raw)
}

/// 字符串 → 文本：`wsp1` 或含换行按内联文本；否则按工作区文件路径读。
pub(super) fn text_of(raw: &str) -> Result<String, String> {
    if raw.trim_start().starts_with("wsp1") || raw.contains('\n') || raw.starts_with("w:") {
        Ok(raw.to_string())
    } else {
        read_text(&confined(raw)?)
    }
}

pub(super) fn flag(args: &Value, name: &str) -> bool {
    args.get(name).and_then(Value::as_bool).unwrap_or(false)
}

pub(super) fn opt_usize(args: &Value, name: &str, default: usize) -> usize {
    args.get(name)
        .and_then(Value::as_u64)
        .map_or(default, |value| value as usize)
}

pub(super) fn opt_u64(args: &Value, name: &str, default: u64) -> u64 {
    args.get(name).and_then(Value::as_u64).unwrap_or(default)
}

pub(super) fn err(error: crate::error::Error) -> String {
    error.to_string()
}
