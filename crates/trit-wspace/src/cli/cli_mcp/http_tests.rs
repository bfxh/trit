//! HTTP 传输的端到端测试：真起监听、真走 TCP，不 mock 套接字。
//!
//! 每个测试自己 bind `127.0.0.1:0`，会话互不影响。客户端只实现够用的一小段
//! HTTP/1.1（`Connection: close` + `Content-Length`），避免引入依赖。

use std::io::{Read, Write};
use std::net::{SocketAddr, TcpStream};
use std::thread;

use serde_json::Value;

/// 起一个仅本测试用的服务，返回真实端口。
fn start() -> SocketAddr {
    let (listener, addr) = super::bind("127.0.0.1:0").expect("bind");
    thread::spawn(move || super::serve_on(listener));
    addr
}

struct Reply {
    status: u16,
    headers: Vec<(String, String)>,
    body: String,
}

impl Reply {
    fn header(&self, name: &str) -> Option<&str> {
        self.headers
            .iter()
            .find(|(key, _)| key.eq_ignore_ascii_case(name))
            .map(|(_, value)| value.as_str())
    }

    fn json(&self) -> Value {
        serde_json::from_str(&self.body).expect("JSON 响应")
    }
}

fn call(addr: SocketAddr, method: &str, path: &str, headers: &[(&str, &str)], body: &str) -> Reply {
    let mut stream = TcpStream::connect(addr).expect("connect");
    let mut request = format!(
        "{method} {path} HTTP/1.1\r\nHost: localhost\r\nContent-Length: {}\r\nConnection: close\r\n",
        body.len()
    );
    for (name, value) in headers {
        request.push_str(&format!("{name}: {value}\r\n"));
    }
    request.push_str("\r\n");
    request.push_str(body);
    stream.write_all(request.as_bytes()).expect("write");
    let mut raw = Vec::new();
    stream.read_to_end(&mut raw).expect("read");
    parse(&raw)
}

fn raw_call(addr: SocketAddr, head: &str) -> Reply {
    let mut stream = TcpStream::connect(addr).expect("connect");
    stream.write_all(head.as_bytes()).expect("write");
    let mut raw = Vec::new();
    stream.read_to_end(&mut raw).expect("read");
    parse(&raw)
}

fn parse(raw: &[u8]) -> Reply {
    let text = String::from_utf8_lossy(raw).to_string();
    let (head, body) = text.split_once("\r\n\r\n").unwrap_or((&text, ""));
    let mut lines = head.split("\r\n");
    let status = lines
        .next()
        .and_then(|line| line.split_whitespace().nth(1))
        .and_then(|code| code.parse().ok())
        .expect("状态行");
    let headers = lines
        .filter_map(|line| line.split_once(':'))
        .map(|(key, value)| (key.trim().to_string(), value.trim().to_string()))
        .collect();
    Reply {
        status,
        headers,
        body: body.to_string(),
    }
}

#[test]
fn initialize_issues_a_session_id() {
    let addr = start();
    let reply = call(
        addr,
        "POST",
        "/mcp",
        &[("Content-Type", "application/json")],
        r#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}"#,
    );
    assert_eq!(reply.status, 200, "{}", reply.body);
    let session = reply.header("mcp-session-id").expect("会话头").to_string();
    assert!(!session.is_empty());
    let body = reply.json();
    assert_eq!(body["result"]["protocolVersion"], "2025-06-18");
    assert_eq!(body["result"]["serverInfo"]["name"], "trit-wspace");
}

#[test]
fn tools_list_needs_a_known_session() {
    let addr = start();
    let body = r#"{"jsonrpc":"2.0","id":2,"method":"tools/list"}"#;
    let missing = call(
        addr,
        "POST",
        "/mcp",
        &[("Content-Type", "application/json")],
        body,
    );
    assert_eq!(missing.status, 400, "{}", missing.body);
    assert_eq!(missing.json()["error"]["code"], -32600);

    let reply = call(
        addr,
        "POST",
        "/mcp",
        &[
            ("Content-Type", "application/json"),
            ("Mcp-Session-Id", "nope"),
        ],
        body,
    );
    assert_eq!(reply.status, 404, "{}", reply.body);
    assert_eq!(reply.json()["error"]["code"], -32001);

    let session = open_session(addr);
    let ok = call(
        addr,
        "POST",
        "/mcp",
        &[
            ("Content-Type", "application/json"),
            ("Mcp-Session-Id", session.as_str()),
        ],
        body,
    );
    assert_eq!(ok.status, 200, "{}", ok.body);
    let tools = ok.json()["result"]["tools"]
        .as_array()
        .expect("tools")
        .len();
    assert_eq!(tools, 22);
}

#[test]
fn delete_closes_the_session() {
    let addr = start();
    let session = open_session(addr);
    let deleted = call(
        addr,
        "DELETE",
        "/mcp",
        &[("Mcp-Session-Id", session.as_str())],
        "",
    );
    assert_eq!(deleted.status, 204, "{}", deleted.body);
    let again = call(
        addr,
        "POST",
        "/mcp",
        &[
            ("Content-Type", "application/json"),
            ("Mcp-Session-Id", session.as_str()),
        ],
        r#"{"jsonrpc":"2.0","id":3,"method":"tools/list"}"#,
    );
    assert_eq!(again.status, 404, "会话删掉后不该还能用");
}

#[test]
fn notifications_get_202_and_no_body() {
    let addr = start();
    let session = open_session(addr);
    let reply = call(
        addr,
        "POST",
        "/mcp",
        &[
            ("Content-Type", "application/json"),
            ("Mcp-Session-Id", session.as_str()),
        ],
        r#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#,
    );
    assert_eq!(reply.status, 202, "{}", reply.body);
    assert!(reply.body.is_empty(), "通知不回包：{}", reply.body);
}

#[test]
fn get_is_not_supported_and_other_paths_are_404() {
    let addr = start();
    assert_eq!(call(addr, "GET", "/mcp", &[], "").status, 405);
    assert_eq!(
        call(
            addr,
            "POST",
            "/other",
            &[("Content-Type", "application/json")],
            "{}"
        )
        .status,
        404
    );
}

#[test]
fn foreign_origin_is_forbidden() {
    let addr = start();
    let reply = call(
        addr,
        "POST",
        "/mcp",
        &[
            ("Content-Type", "application/json"),
            ("Origin", "http://evil.example.com"),
        ],
        r#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}"#,
    );
    assert_eq!(reply.status, 403, "{}", reply.body);
    let local = call(
        addr,
        "POST",
        "/mcp",
        &[
            ("Content-Type", "application/json"),
            ("Origin", "http://localhost:3000"),
        ],
        r#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}"#,
    );
    assert_eq!(local.status, 200, "{}", local.body);
}

#[test]
fn oversized_body_is_rejected_before_reading() {
    let addr = start();
    let head = format!(
        "POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: {}\r\n\r\n",
        super::MAX_BODY + 1
    );
    let reply = raw_call(addr, &head);
    assert_eq!(reply.status, 413, "{}", reply.body);
}

#[test]
fn chunked_and_wrong_content_type_are_refused() {
    let addr = start();
    let chunked = raw_call(
        addr,
        "POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nTransfer-Encoding: chunked\r\n\r\n",
    );
    assert_eq!(chunked.status, 411);
    let wrong = call(
        addr,
        "POST",
        "/mcp",
        &[("Content-Type", "text/plain")],
        "{}",
    );
    assert_eq!(wrong.status, 415);
}

#[test]
fn unsupported_protocol_header_is_refused() {
    let addr = start();
    let session = open_session(addr);
    let reply = call(
        addr,
        "POST",
        "/mcp",
        &[
            ("Content-Type", "application/json"),
            ("Mcp-Session-Id", session.as_str()),
            ("MCP-Protocol-Version", "1999-01-01"),
        ],
        r#"{"jsonrpc":"2.0","id":9,"method":"tools/list"}"#,
    );
    assert_eq!(reply.status, 400, "{}", reply.body);
}

#[test]
fn non_loopback_bind_is_refused() {
    assert!(super::bind("0.0.0.0:0").is_err(), "默认不开对外监听");
    assert!(super::bind("not-an-addr").is_err());
}

/// 走一次 initialize，拿到会话 id。
fn open_session(addr: SocketAddr) -> String {
    let reply = call(
        addr,
        "POST",
        "/mcp",
        &[("Content-Type", "application/json")],
        r#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}"#,
    );
    assert_eq!(reply.status, 200, "{}", reply.body);
    reply.header("mcp-session-id").expect("会话头").to_string()
}
