//! HTTP/1.1 单值头唯一性与 Host 必备校验，避免同名头取首值造成检查与代理歧义。

use super::{Rejected, reject};

fn single_valued(name: &str) -> bool {
    [
        "host",
        "origin",
        "content-type",
        "mcp-session-id",
        "mcp-protocol-version",
    ]
    .iter()
    .any(|known| name.eq_ignore_ascii_case(known))
}

pub(super) fn check_line(
    seen: &[(String, String)],
    name: &str,
    value: &str,
) -> Result<(), Rejected> {
    if name.eq_ignore_ascii_case("host") && value.is_empty() {
        return Err(reject(400, "Host 不能为空"));
    }
    if single_valued(name) && seen.iter().any(|(key, _)| key.eq_ignore_ascii_case(name)) {
        return Err(reject(400, format!("重复的 {name} 请求头")));
    }
    Ok(())
}

pub(super) fn check_end(headers: &[(String, String)]) -> Result<(), Rejected> {
    if !headers
        .iter()
        .any(|(key, _)| key.eq_ignore_ascii_case("host"))
    {
        return Err(reject(400, "缺少 Host 请求头"));
    }
    Ok(())
}