//! JSON-RPC 批次条目上限：拦住在一次 HTTP 请求里复制大量响应造成的放大。

use serde_json::Value;

pub(super) const MAX_BATCH: usize = 64;

/// 批次条目超过上限时返回可直接写出的 JSON-RPC 错误体。
pub(super) fn error_if_large(count: usize) -> Option<String> {
    if count > MAX_BATCH {
        return Some(super::error_body(
            Value::Null,
            -32600,
            &format!("JSON-RPC 批次条目 {count} 超过上限 {MAX_BATCH}"),
        ));
    }
    None
}
