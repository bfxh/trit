//! 出网守卫：URL 校验（SSRF 防护）。
//!
//! 硬约束：服务端请求 URL 时仅允许 http/https；请求前校验 host，
//! 拒绝 localhost、环回、私有和保留地址；域名解析后**对每个解析出的 IP 复核**。
//! 真正发起请求时必须连接 [`resolve_public_ips`] 返回的 IP（固定本次解析结果），
//! 不得在校验后再次解析域名，否则仍有 DNS 重绑定窗口。本 crate 的同步传输不经
//! URL（字面 `IP:端口`），本守卫供一切未来出网调用（网站、炼化数据源）统一使用。

use std::io;
use std::net::{IpAddr, ToSocketAddrs};

#[path = "net_ips.rs"]
mod net_ips;
pub use net_ips::is_forbidden_ip;
use net_ips::valid_port;

fn resolver_for_url(host_port: &str) -> io::Result<Vec<IpAddr>> {
    host_port
        .to_socket_addrs()
        .map(|it| it.map(|s| s.ip()).collect())
}

/// 校验一个出网 URL；通过才允许发起请求。
pub fn check_url(url: &str) -> Result<(), String> {
    resolve_public_ips_with(url, &resolver_for_url).map(|_| ())
}

/// 系统解析器版：通过时返回本次解析出的公网 IP 列表，调用方应直接连接这些 IP。
pub fn resolve_public_ips(url: &str) -> Result<Vec<IpAddr>, String> {
    resolve_public_ips_with(url, &resolver_for_url)
}

/// 可注入解析器的校验（测试确定性 / 自定义 DNS 策略）。
pub fn check_url_with(
    url: &str,
    resolve: &dyn Fn(&str) -> io::Result<Vec<IpAddr>>,
) -> Result<(), String> {
    resolve_public_ips_with(url, resolve).map(|_| ())
}

/// 可注入解析器的校验并返回固定 IP 列表（字面 IP 或域名解析结果）。
pub fn resolve_public_ips_with(
    url: &str,
    resolve: &dyn Fn(&str) -> io::Result<Vec<IpAddr>>,
) -> Result<Vec<IpAddr>, String> {
    let bad = |why: &str| Err::<Vec<IpAddr>, String>(format!("URL 拒绝（{why}）：{url:?}"));
    let Some((scheme, rest)) = url.split_once("://") else {
        return bad("缺 scheme");
    };
    if scheme != "http" && scheme != "https" {
        return bad("仅允许 http/https");
    }
    let authority = rest.split(['/', '?', '#']).next().unwrap_or("");
    if authority.is_empty() {
        return bad("空 authority");
    }
    // userinfo / 反斜杠 / 控制字符会让校验器与下游 URL 解析器对 host 产生歧义。
    if authority.contains('@') {
        return bad("拒绝 userinfo");
    }
    if authority
        .chars()
        .any(|c| c == '\\' || c.is_control() || c.is_whitespace())
    {
        return bad("authority 含非法字符");
    }
    let host = if let Some(rest6) = authority.strip_prefix('[') {
        let Some((inside, after)) = rest6.split_once(']') else {
            return bad("IPv6 方括号不匹配");
        };
        if !after.is_empty() {
            let Some(port) = after.strip_prefix(':') else {
                return bad("IPv6 字面量后有多余字符");
            };
            if !valid_port(port) {
                return bad("端口不合法");
            }
        }
        inside
    } else {
        match authority.rsplit_once(':') {
            Some((h, p)) => {
                if h.contains(':') || !valid_port(p) {
                    return bad("host/端口格式不合法");
                }
                h
            }
            None => authority,
        }
    };
    if host.is_empty() {
        return bad("空 host");
    }
    if host
        .chars()
        .any(|c| c.is_control() || c.is_whitespace() || c == '/' || c == '\\')
    {
        return bad("host 含非法字符");
    }
    let host_norm = host.trim_end_matches('.');
    if host_norm.eq_ignore_ascii_case("localhost")
        || host_norm.to_ascii_lowercase().ends_with(".localhost")
    {
        return bad("localhost");
    }
    match host.parse::<IpAddr>() {
        Ok(ip) => {
            if is_forbidden_ip(ip) {
                return bad("环回/私有/保留地址");
            }
            Ok(vec![ip])
        }
        Err(_) => {
            // 域名：解析后逐 IP 复核，返回固定结果供调用方直接连接。
            let ips = resolve(&format!("{host}:0"))
                .map_err(|_| format!("URL 拒绝（域名解析失败）：{url:?}"))?;
            if ips.is_empty() {
                return bad("域名无解析结果");
            }
            if ips.iter().any(|ip| is_forbidden_ip(*ip)) {
                return bad("解析到环回/私有/保留地址");
            }
            Ok(ips)
        }
    }
}

#[cfg(test)]
#[path = "net_tests.rs"]
mod tests;
