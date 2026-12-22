//! 请求头级预检：在读 POST 请求体、占预算和解析 JSON-RPC 之前拒绝无效来源、路由、
//! Content-Type、协议版本与不存在的会话。

use serde_json::Value;

use super::request::{Rejected, origin_allowed};
use super::{
    PROTOCOL_VERSIONS, SESSION_HEADER, Sessions, VERSION_HEADER, content_type_is_json, error_body,
    header,
};

pub(super) fn check(
    sessions: &Sessions,
    method: &str,
    path: &str,
    headers: &[(String, String)],
) -> Result<(), Rejected> {
    if let Some(origin) = header(headers, "origin")
        && !origin_allowed(origin)
    {
        return Err(Rejected {
            status: 403,
            message: "origin not allowed".into(),
        });
    }
    if path != "/mcp" {
        return Err(Rejected {
            status: 404,
            message: "only /mcp is served".into(),
        });
    }
    if method != "POST" {
        return Ok(());
    }
    if !content_type_is_json(headers) {
        return Err(Rejected {
            status: 415,
            message: "Content-Type must be application/json".into(),
        });
    }
    if let Some(version) = header(headers, VERSION_HEADER)
        && !PROTOCOL_VERSIONS.contains(&version)
    {
        return Err(Rejected {
            status: 400,
            message: "unsupported MCP-Protocol-Version".into(),
        });
    }
    if let Some(id) = header(headers, SESSION_HEADER)
        && !sessions
            .map
            .lock()
            .map(|map| map.contains_key(id))
            .unwrap_or(false)
    {
        return Err(Rejected {
            status: 404,
            message: error_body(Value::Null, -32001, "会话不存在，请重新 initialize"),
        });
    }
    Ok(())
}
