//! MCP HTTP 请求解析、Origin 校验与连接超时。
//!
//! 只接受无歧义的 HTTP/1.1：单空格请求行、合法头名、唯一的十进制 Content-Length；
//! 重复/非法长度、任何 Transfer-Encoding、畸形头与截断请求体一律拒绝，避免反向代理
//! 与本服务对请求边界理解不一致（请求走私/截断）。

use std::io::{self, Read};
use std::net::TcpStream;
use std::time::Duration;

use super::{MAX_BODY, MAX_HEAD};

/// 单连接读写超时：阻塞在半个头/半个体上的连接到点释放，避免慢速攻击占满线程。
pub(super) const REQUEST_WAIT: Duration = Duration::from_secs(15);

/// 一次解析完的请求。
pub(super) struct Request {
    pub(super) method: String,
    pub(super) path: String,
    pub(super) headers: Vec<(String, String)>,
    pub(super) body: Vec<u8>,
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

fn is_token_byte(byte: u8) -> bool {
    byte.is_ascii_alphanumeric() || b"!#$%&'*+-.^_`|~".contains(&byte)
}
type Head = (String, String, Vec<(String, String)>, usize);
fn parse_head(head: &str) -> Result<Head, Rejected> {
    let mut lines = head.split("\r\n");
    let request_line = lines.next().unwrap_or("");
    let parts: Vec<&str> = request_line.split(' ').collect();
    if parts.len() != 3 || parts.iter().any(|part| part.is_empty()) {
        return Err(reject(400, "请求行必须是 method SP target SP HTTP/1.1"));
    }
    let (method, target, version) = (parts[0], parts[1], parts[2]);
    if !method.bytes().all(is_token_byte)
        || !target.starts_with('/')
        || target.bytes().any(|byte| byte <= 0x20 || byte == 0x7f)
        || version != "HTTP/1.1"
    {
        return Err(reject(400, "非法请求行"));
    }
    let mut content_length: Option<usize> = None;
    let mut headers: Vec<(String, String)> = Vec::new();
    for line in lines {
        if line.is_empty() {
            break;
        }
        let Some((name, raw_value)) = line.split_once(':') else {
            return Err(reject(400, "请求头缺少冒号或存在折叠行"));
        };
        if name.is_empty() || !name.bytes().all(is_token_byte) {
            return Err(reject(400, "非法请求头名"));
        }
        let value = raw_value.trim_matches([' ', '\t']);
        if value
            .bytes()
            .any(|byte| (byte < 0x20 && byte != b'\t') || byte == 0x7f)
        {
            return Err(reject(400, "请求头值含控制字符"));
        }
        if name.eq_ignore_ascii_case("content-length") {
            if content_length.is_some() {
                return Err(reject(400, "重复的 Content-Length"));
            }
            if value.is_empty() || !value.bytes().all(|byte| byte.is_ascii_digit()) {
                return Err(reject(400, "Content-Length 非法"));
            }
            let length = value
                .parse::<usize>()
                .map_err(|_| reject(400, "Content-Length 非法"))?;
            content_length = Some(length);
        } else if name.eq_ignore_ascii_case("transfer-encoding") {
            return Err(reject(411, "只接受带 Content-Length 的请求"));
        }
        headers.push((name.to_string(), value.to_string()));
    }
    Ok((
        method.to_ascii_uppercase(),
        target.to_string(),
        headers,
        content_length.unwrap_or(0),
    ))
}

pub(super) fn read_request(stream: &mut TcpStream) -> Result<Request, Rejected> {
    let mut buffer = Vec::new();
    let mut chunk = [0u8; 4096];
    let head_end = loop {
        if let Some(position) = find(&buffer, b"\r\n\r\n") {
            break position + 4;
        }
        if buffer.len() > MAX_HEAD {
            return Err(reject(431, "请求头过大"));
        }
        let read = stream.read(&mut chunk).map_err(io_rejected)?;
        if read == 0 {
            return Err(reject(400, "连接提前关闭"));
        }
        buffer.extend_from_slice(&chunk[..read]);
    };
    if head_end > MAX_HEAD {
        return Err(reject(431, "请求头过大"));
    }
    let head = std::str::from_utf8(&buffer[..head_end])
        .map_err(|_| reject(400, "请求头不是合法 UTF-8"))?;
    let (method, target, headers, content_length) = parse_head(head)?;
    if content_length > MAX_BODY {
        return Err(reject(413, "请求体过大"));
    }
    let mut body = buffer[head_end..].to_vec();
    while body.len() < content_length {
        let read = stream.read(&mut chunk).map_err(io_rejected)?;
        if read == 0 {
            return Err(reject(400, "请求体不完整"));
        }
        body.extend_from_slice(&chunk[..read]);
    }
    body.truncate(content_length);
    let path = target
        .split(['?', '#'])
        .next()
        .unwrap_or(&target)
        .to_string();
    Ok(Request {
        method,
        path,
        headers,
        body,
    })
}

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
