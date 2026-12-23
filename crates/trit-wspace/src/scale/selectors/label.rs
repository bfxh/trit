//! 选择器错误回显的截断标签与无分配分段：超长 JSON 键/片段不随错误消息一起放大。

const MAX_LABEL_CHARS: usize = 80;

pub(super) fn text(raw: &str) -> String {
    match raw.char_indices().nth(MAX_LABEL_CHARS) {
        Some((end, _)) => format!("{}…", &raw[..end]),
        None => raw.to_string(),
    }
}

/// 恰好切成 `arity` 段才返回；多段/缺段在分配 Vec 前直接拒绝。
pub(super) fn segments(key: &str, arity: usize) -> Option<Vec<&str>> {
    if key.split(':').take(arity.saturating_add(1)).count() != arity {
        return None;
    }
    Some(key.splitn(arity, ':').collect())
}
