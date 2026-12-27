//! MCP HTTP 请求解析、Origin 校验与连接超时。
//!
//! 只接受无歧义的 HTTP/1.1：单空格请求行、合法头名、唯一的十进制 Content-Length；
//! 重复/非法长度、任何 Transfer-Encoding、畸形头与截断请求体一律拒绝，避免反向代理
//! 与本服务对请求边界理解不一致（请求走私/截断）。

use std::io;
use std::net::TcpStream;
use std::time::Duration;

use body::BodyPermit;
/// 单连接读写超时：阻塞在半个头/半个体上的连接到点释放，避免慢速攻击占满线程。
pub(super) const REQUEST_WAIT: Duration = Duration::from_secs(15);
/// 一次解析完的请求。
pub(super) struct Request {
    pub(super) method: String,
    pub(super) headers: Vec<(String, String)>,
    pub(super) body: Vec<u8>,
    _permit: Option<BodyPermit>,
}

/// 读请求失败时的状态码：400 报文坏、413 太大、411 缺长度/不支持 TE。
pub(super) struct Rejected {
    pub(super) status: u16,
    pub(super) message: String,
}
pub(super) fn configure_stream(stream: &TcpStream, wait: Duration) -> io::Result<()> {
    stream.set_read_timeout(Some(wait))?;
    stream.set_write_timeout(Some(wait))
}

fn reject(status: u16, message: impl Into<String>) -> Rejected {
    Rejected {
        status,
        message: message.into(),
    }
}

mod body;
mod checked;
mod deadline;
pub(super) mod head;
#[cfg(test)]
mod read;
mod read_head;
pub(super) use body::BodyBudget;
pub(super) use checked::read_request_checked;

/// `Origin` 只放行本机来源（精确主机 + 合法端口）；防 DNS rebinding 与畸形解析绕过。
pub(super) fn origin_allowed(origin: &str) -> bool {
    let Some((scheme, rest)) = origin.split_once("://") else {
        return false;
    };
    if !scheme.eq_ignore_ascii_case("http") && !scheme.eq_ignore_ascii_case("https") {
        return false;
    }
    let authority = rest;
    if authority.is_empty() || authority.contains(['/', '?', '#']) || authority.contains('@') {
        return false;
    }
    let host = if let Some(inner) = authority.strip_prefix('[') {
        let Some((host, after)) = inner.split_once(']') else {
            return false;
        };
        if !after.is_empty() && !after.strip_prefix(':').is_some_and(valid_port) {
            return false;
        }
        host
    } else {
        let (host, port) = authority
            .split_once(':')
            .map_or((authority, None), |(host, port)| (host, Some(port)));
        if host.is_empty() || host.contains(':') || port.is_some_and(|port| !valid_port(port)) {
            return false;
        }
        host
    };
    matches!(
        host.to_ascii_lowercase().as_str(),
        "localhost" | "127.0.0.1" | "::1"
    )
}

fn valid_port(text: &str) -> bool {
    !text.is_empty()
        && text.len() <= 5
        && text.bytes().all(|byte| byte.is_ascii_digit())
        && text.parse::<u16>().is_ok_and(|port| port > 0)
}

fn io_rejected(error: io::Error) -> Rejected {
    reject(400, format!("读请求失败：{error}"))
}

fn find(haystack: &[u8], needle: &[u8]) -> Option<usize> {
    haystack
        .windows(needle.len())
        .position(|window| window == needle)
}
