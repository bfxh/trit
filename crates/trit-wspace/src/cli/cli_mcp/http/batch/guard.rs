//! HTTP JSON 预检与批次上限：顶层条目数和节点预算都在 `serde_json` 解析前生效。

use serde_json::Value;

use super::{MAX_BATCH, MAX_JSON_NODES};

/// 批次条目超过上限时返回可直接写出的 JSON-RPC 错误体。
pub(crate) fn error_if_large(count: usize) -> Option<String> {
    if count > MAX_BATCH {
        return Some(super::super::error_body(
            Value::Null,
            -32600,
            &format!("JSON-RPC 批次条目 {count} 超过上限 {MAX_BATCH}"),
        ));
    }
    None
}

/// 在 `serde_json::from_slice` 前扫描一次；顶层批次超限优先报批次数，否则报节点预算。
pub(crate) fn precheck(body: &[u8]) -> Result<(), String> {
    let start = body
        .iter()
        .position(|byte| !matches!(byte, b' ' | b'\t' | b'\r' | b'\n'))
        .unwrap_or(body.len());
    let top_array = body.get(start) == Some(&b'[');
    let mut depth = 0usize;
    let mut in_string = false;
    let mut escaped = false;
    let mut boundary = true;
    let (mut nodes, mut commas) = (0usize, 0usize);
    for &byte in &body[start..] {
        if in_string {
            if escaped {
                escaped = false;
            } else if byte == b'\\' {
                escaped = true;
            } else if byte == b'"' {
                in_string = false;
            }
            continue;
        }
        match byte {
            b'"' => {
                in_string = true;
                nodes = nodes.saturating_add(1);
                boundary = false;
            }
            b'[' | b'{' => {
                depth = depth.saturating_add(1);
                nodes = nodes.saturating_add(1);
                boundary = true;
            }
            b']' | b'}' => {
                depth = depth.saturating_sub(1);
                boundary = false;
            }
            b',' => {
                if top_array && depth == 1 {
                    commas = commas.saturating_add(1);
                }
                boundary = true;
            }
            b':' => boundary = true,
            b' ' | b'\t' | b'\r' | b'\n' => {}
            b'-' | b'0'..=b'9' | b't' | b'f' | b'n' => {
                if boundary {
                    nodes = nodes.saturating_add(1);
                }
                boundary = false;
            }
            _ => boundary = false,
        }
    }
    if top_array
        && commas >= MAX_BATCH
        && let Some(body) = error_if_large(commas.saturating_add(1))
    {
        return Err(body);
    }
    if nodes > MAX_JSON_NODES {
        return Err(super::super::error_body(
            Value::Null,
            -32600,
            &format!("JSON 节点数 {nodes} 超过上限 {MAX_JSON_NODES}"),
        ));
    }
    Ok(())
}
