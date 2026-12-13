//! MCP over Streamable HTTP：一条 `/mcp` 端点，会话靠 `Mcp-Session-Id` 认。
//!
//! 只做请求-应答这一半：`POST` 收一帧 JSON-RPC 就地回一帧；`GET`（服务端主动
//! 推送的 SSE 长连接）回 405，`DELETE` 结束会话。`Mcp::dispatch` 与工具面完全
//! 复用，所以 HTTP 与 stdio 看到的是同一套错误码、同一份 artifact 缓存语义。
//!
//! 安全边界（与 stdio 的差别都在这里）：
//! - 只绑回环地址：对外暴露要走反向代理 + TLS，不在进程里开这个口子；
//! - 带 `Origin` 的请求必须是本机来源，挡 DNS rebinding；
//! - 请求头 64 KiB、请求体 32 MiB，超了先回 413 再关连接；
//! - 会话数有上限，`DELETE` 之外不主动回收（HTTP 无连接生命周期可依）。

use std::collections::HashMap;
use std::io::{self, Read, Write};
use std::net::{SocketAddr, TcpListener, TcpStream};
use std::sync::atomic::{AtomicU64, AtomicUsize, Ordering};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::{SystemTime, UNIX_EPOCH};

use serde_json::{Value, json};

use crate::mcp::{Mcp, PROTOCOL_VERSIONS};

/// 请求头上限：够长的 Bearer/UA，但不给慢速攻击留内存。
pub(crate) const MAX_HEAD: usize = 64 * 1024;
/// 请求体上限：与 stdio 的单帧上限对齐，超过走 413。
pub(crate) const MAX_BODY: usize = 32 * 1024 * 1024;
/// 同时在处理的连接数上限（每连接一线程）。
const MAX_CONNS: usize = 64;
/// 会话数上限：只增不删的客户端不该把进程撑爆。
const MAX_SESSIONS: usize = 64;

const SESSION_HEADER: &str = "mcp-session-id";
const VERSION_HEADER: &str = "mcp-protocol-version";

/// 会话表：一个会话一份 `Mcp`，缓存与指标各自独立。
#[derive(Default)]
struct Sessions {
    map: Mutex<HashMap<String, Mcp>>,
}

impl Sessions {
    fn get(&self, id: &str) -> Option<Mcp> {
        self.map.lock().ok()?.get(id).cloned()
    }

    /// 新建会话；到上限就返回 `None`（调用方回 503）。
    fn open(&self) -> Option<(String, Mcp)> {
        let mut map = self.map.lock().ok()?;
        if map.len() >= MAX_SESSIONS {
            return None;
        }
        let id = new_session_id();
        let mcp = Mcp::new();
        map.insert(id.clone(), mcp.clone());
        Some((id, mcp))
    }

    fn close(&self, id: &str) -> bool {
        self.map
            .lock()
            .map(|mut map| map.remove(id).is_some())
            .unwrap_or(false)
    }
}

/// 绑定监听并阻塞服务，直到进程退出或监听失败。
pub(crate) fn serve(addr: &str) -> Result<(), String> {
    let (listener, bound) = bind(addr)?;
    eprintln!("trit-wspace mcp: HTTP 传输在 http://{bound}/mcp 上监听（仅回环）");
    serve_on(listener)
}

/// 只接受回环地址：`0.0.0.0` 这类入口由反向代理承担。
fn bind(addr: &str) -> Result<(TcpListener, SocketAddr), String> {
    let parsed: SocketAddr = addr
        .parse()
        .map_err(|_| format!("监听地址要写成 ip:port（例如 127.0.0.1:8765）：{addr}"))?;
    if !parsed.ip().is_loopback() {
        return Err(format!(
            "只允许绑回环地址（收到 {parsed}）：对外暴露请用反向代理 + TLS"
        ));
    }
    let listener =
        TcpListener::bind(parsed).map_err(|error| format!("绑定 {parsed} 失败：{error}"))?;
    let bound = listener
        .local_addr()
        .map_err(|error| format!("取本地监听地址失败：{error}"))?;
    Ok((listener, bound))
}

fn serve_on(listener: TcpListener) -> Result<(), String> {
    let sessions = Arc::new(Sessions::default());
    let live = Arc::new(AtomicUsize::new(0));
    for stream in listener.incoming() {
        let stream = stream.map_err(|error| format!("accept 失败：{error}"))?;
        if live.fetch_add(1, Ordering::AcqRel) >= MAX_CONNS {
            live.fetch_sub(1, Ordering::AcqRel);
            let mut stream = stream;
            let _ = respond(&mut stream, 503, &[], b"too many connections");
            continue;
        }
        let sessions = Arc::clone(&sessions);
        let live = Arc::clone(&live);
        thread::spawn(move || {
            let mut stream = stream;
            let _ = handle(&mut stream, &sessions);
            live.fetch_sub(1, Ordering::AcqRel);
        });
    }
    Ok(())
}

/// 一次解析完的请求。
struct Request {
    method: String,
    path: String,
    headers: Vec<(String, String)>,
    body: Vec<u8>,
}

/// 读请求失败时的状态码：400 报文坏、413 太大、411 缺长度。
struct Rejected {
    status: u16,
    message: String,
}

fn handle(stream: &mut TcpStream, sessions: &Sessions) -> io::Result<()> {
    let request = match read_request(stream) {
        Ok(request) => request,
        Err(rejected) => {
            let body = rejected.message.into_bytes();
            return respond(stream, rejected.status, &[], &body);
        }
    };
    if let Some(origin) = header(&request.headers, "origin")
        && !origin_allowed(origin)
    {
        return respond(stream, 403, &[], b"origin not allowed");
    }
    if request.path != "/mcp" {
        return respond(stream, 404, &[], b"only /mcp is served");
    }
    match request.method.as_str() {
        "POST" => post(stream, sessions, &request),
        "DELETE" => delete(stream, sessions, &request),
        "GET" | "HEAD" => respond(stream, 405, &[("Allow", "POST, DELETE")], b""),
        _ => respond(stream, 405, &[("Allow", "POST, DELETE")], b""),
    }
}

fn post(stream: &mut TcpStream, sessions: &Sessions, request: &Request) -> io::Result<()> {
    if !content_type_is_json(&request.headers) {
        return respond(stream, 415, &[], b"Content-Type must be application/json");
    }
    if let Some(version) = header(&request.headers, VERSION_HEADER)
        && !PROTOCOL_VERSIONS.contains(&version)
    {
        return respond(stream, 400, &[], b"unsupported MCP-Protocol-Version");
    }
    let parsed: Value = match serde_json::from_slice(&request.body) {
        Ok(value) => value,
        Err(error) => {
            let body = error_body(Value::Null, -32700, &format!("JSON 解析失败：{error}"));
            return respond(stream, 400, &[], body.as_bytes());
        }
    };
    let batch = parsed.is_array();
    let messages: Vec<Value> = match parsed {
        Value::Array(items) => items,
        single => vec![single],
    };
    if messages.is_empty() {
        let body = error_body(Value::Null, -32600, "空的 JSON-RPC 批次");
        return respond(stream, 400, &[], body.as_bytes());
    }
    let (session_id, opened, mcp) = match header(&request.headers, SESSION_HEADER) {
        Some(id) => match sessions.get(id) {
            Some(mcp) => (id.to_string(), false, mcp),
            None => {
                let body = error_body(Value::Null, -32001, "会话不存在，请重新 initialize");
                return respond(stream, 404, &[], body.as_bytes());
            }
        },
        None if messages.iter().any(is_initialize) => match sessions.open() {
            Some((id, mcp)) => (id, true, mcp),
            None => return respond(stream, 503, &[], b"too many sessions"),
        },
        None => {
            let body = error_body(Value::Null, -32600, "缺少 Mcp-Session-Id");
            return respond(stream, 400, &[], body.as_bytes());
        }
    };
    let responses: Vec<Value> = messages
        .iter()
        .filter_map(|message| mcp.dispatch(message))
        .collect();
    let session_header = ("Mcp-Session-Id", session_id.as_str());
    if responses.is_empty() {
        // 纯通知：202 且不带 body，客户端据此不再等。
        return respond(stream, 202, &[session_header], b"");
    }
    let payload = if batch {
        Value::Array(responses)
    } else {
        responses.into_iter().next().unwrap_or(Value::Null)
    };
    let body = serde_json::to_vec(&payload).map_err(io::Error::other)?;
    let extra: Vec<(&str, &str)> = if opened {
        vec![session_header]
    } else {
        Vec::new()
    };
    respond(stream, 200, &extra, &body)
}

fn delete(stream: &mut TcpStream, sessions: &Sessions, request: &Request) -> io::Result<()> {
    let Some(id) = header(&request.headers, SESSION_HEADER) else {
        return respond(stream, 400, &[], b"missing Mcp-Session-Id");
    };
    if sessions.close(id) {
        respond(stream, 204, &[], b"")
    } else {
        respond(stream, 404, &[], b"unknown session")
    }
}

fn is_initialize(message: &Value) -> bool {
    message.get("method").and_then(Value::as_str) == Some("initialize")
}

fn content_type_is_json(headers: &[(String, String)]) -> bool {
    header(headers, "content-type").is_some_and(|value| {
        value
            .split(';')
            .next()
            .is_some_and(|kind| kind.trim().eq_ignore_ascii_case("application/json"))
    })
}

fn header<'a>(headers: &'a [(String, String)], name: &str) -> Option<&'a str> {
    headers
        .iter()
        .find(|(key, _)| key.eq_ignore_ascii_case(name))
        .map(|(_, value)| value.as_str())
}

/// `Origin` 只放行本机来源：浏览器里的恶意页面不该借 DNS rebinding 打进来。
fn origin_allowed(origin: &str) -> bool {
    let rest = origin.split_once("://").map_or(origin, |(_, rest)| rest);
    let authority = rest.split(['/', '?']).next().unwrap_or(rest);
    let host = if let Some(inner) = authority.strip_prefix('[') {
        inner.split(']').next().unwrap_or(inner)
    } else {
        authority.split(':').next().unwrap_or(authority)
    };
    matches!(
        host.to_ascii_lowercase().as_str(),
        "localhost" | "127.0.0.1" | "::1"
    )
}

fn error_body(id: Value, code: i64, message: &str) -> String {
    json!({"jsonrpc": "2.0", "id": id, "error": {"code": code, "message": message}}).to_string()
}

/// 会话 id：进程级随机种子（`RandomState`）+ 计数器 + 时间，够挡住猜。
fn new_session_id() -> String {
    use std::hash::{BuildHasher, Hasher};
    static COUNTER: AtomicU64 = AtomicU64::new(0);
    let mut left = std::collections::hash_map::RandomState::new().build_hasher();
    left.write_u64(COUNTER.fetch_add(1, Ordering::Relaxed));
    left.write_u128(
        SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|elapsed| elapsed.as_nanos())
            .unwrap_or(0),
    );
    let right = std::collections::hash_map::RandomState::new()
        .build_hasher()
        .finish();
    format!("{:016x}{:016x}", left.finish(), right)
}

fn read_request(stream: &mut TcpStream) -> Result<Request, Rejected> {
    let mut buffer = Vec::new();
    let mut chunk = [0u8; 4096];
    let head_end = loop {
        if let Some(position) = find(&buffer, b"\r\n\r\n") {
            break position + 4;
        }
        if buffer.len() > MAX_HEAD {
            return Err(Rejected {
                status: 431,
                message: "请求头过大".to_string(),
            });
        }
        let read = stream.read(&mut chunk).map_err(io_rejected)?;
        if read == 0 {
            return Err(Rejected {
                status: 400,
                message: "连接提前关闭".to_string(),
            });
        }
        buffer.extend_from_slice(&chunk[..read]);
    };
    let head = String::from_utf8_lossy(&buffer[..head_end]).to_string();
    let mut lines = head.split("\r\n");
    let mut parts = lines.next().unwrap_or("").split_whitespace();
    let method = parts.next().unwrap_or("").to_ascii_uppercase();
    let target = parts.next().unwrap_or("");
    let mut headers: Vec<(String, String)> = Vec::new();
    let mut content_length = 0usize;
    let mut chunked = false;
    for line in lines {
        let Some((key, value)) = line.split_once(':') else {
            continue;
        };
        let (key, value) = (key.trim().to_string(), value.trim().to_string());
        if key.eq_ignore_ascii_case("content-length") {
            content_length = value.parse().unwrap_or(0);
        }
        if key.eq_ignore_ascii_case("transfer-encoding") && value.eq_ignore_ascii_case("chunked") {
            chunked = true;
        }
        headers.push((key, value));
    }
    if chunked {
        return Err(Rejected {
            status: 411,
            message: "只接受带 Content-Length 的请求".to_string(),
        });
    }
    if content_length > MAX_BODY {
        return Err(Rejected {
            status: 413,
            message: "请求体过大".to_string(),
        });
    }
    let mut body = buffer[head_end..].to_vec();
    while body.len() < content_length {
        let read = stream.read(&mut chunk).map_err(io_rejected)?;
        if read == 0 {
            break;
        }
        body.extend_from_slice(&chunk[..read]);
    }
    body.truncate(content_length);
    let path = target
        .split(['?', '#'])
        .next()
        .unwrap_or(target)
        .to_string();
    Ok(Request {
        method,
        path,
        headers,
        body,
    })
}

fn io_rejected(error: io::Error) -> Rejected {
    Rejected {
        status: 400,
        message: format!("读请求失败：{error}"),
    }
}

fn find(haystack: &[u8], needle: &[u8]) -> Option<usize> {
    haystack
        .windows(needle.len())
        .position(|window| window == needle)
}

fn respond(
    stream: &mut TcpStream,
    status: u16,
    extra: &[(&str, &str)],
    body: &[u8],
) -> io::Result<()> {
    let mut head = format!(
        "HTTP/1.1 {status} {}\r\nContent-Length: {}\r\nConnection: close\r\n",
        reason(status),
        body.len()
    );
    if !body.is_empty() {
        head.push_str("Content-Type: application/json\r\n");
    }
    for (name, value) in extra {
        head.push_str(&format!("{name}: {value}\r\n"));
    }
    stream.write_all(head.as_bytes())?;
    stream.write_all(b"\r\n")?;
    stream.write_all(body)
}

fn reason(status: u16) -> &'static str {
    match status {
        200 => "OK",
        202 => "Accepted",
        204 => "No Content",
        400 => "Bad Request",
        403 => "Forbidden",
        404 => "Not Found",
        405 => "Method Not Allowed",
        411 => "Length Required",
        413 => "Payload Too Large",
        415 => "Unsupported Media Type",
        431 => "Request Header Fields Too Large",
        503 => "Service Unavailable",
        _ => "OK",
    }
}

#[cfg(test)]
#[path = "http_tests.rs"]
mod tests;
