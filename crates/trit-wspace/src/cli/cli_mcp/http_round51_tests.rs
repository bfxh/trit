//! 第五十一轮红队回归 R206–R207：错误响应的 Content-Type 与 204 的响应分帧。

use std::io::{Read, Write};
use std::net::{Shutdown, SocketAddr, TcpStream};
use std::thread;

use serde_json::Value;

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
}

fn send(
    addr: SocketAddr,
    method: &str,
    headers: &[(&str, &str)],
    body: &str,
) -> Reply {
    let mut stream = TcpStream::connect(addr).expect("connect");
    let mut request = format!(
        "{method} /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Length: {}\r\nConnection: close\r\n",
        body.len()
    );
    for (name, value) in headers {
        request.push_str(&format!("{name}: {value}\r\n"));
    }
    request.push_str("\r\n");
    request.push_str(body);
    stream.write_all(request.as_bytes()).expect("write");
    stream.shutdown(Shutdown::Write).expect("shutdown");
    let mut raw = Vec::new();
    stream.read_to_end(&mut raw).expect("read");
    let text = String::from_utf8_lossy(&raw).to_string();
    let (head, body) = text.split_once("\r\n\r\n").unwrap_or((&text, ""));
    let mut lines = head.split("\r\n");
    let status = lines
        .next()
        .and_then(|line| line.split_whitespace().nth(1))
        .and_then(|code| code.parse().ok())
        .unwrap_or(0);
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
fn r206_http_error_content_types_match_body() {
    let addr = start();
    let plain = send(
        addr,
        "POST",
        &[
            ("Origin", "http://evil.example"),
            ("Content-Type", "application/json"),
        ],
        "{}",
    );
    assert_eq!(plain.status, 403, "{}", plain.body);
    assert_eq!(
        plain.header("content-type"),
        Some("text/plain; charset=utf-8")
    );
    assert_eq!(plain.body, "origin not allowed");

    let json = send(
        addr,
        "POST",
        &[
            ("Content-Type", "application/json"),
            ("Mcp-Session-Id", "missing"),
        ],
        "{}",
    );
    assert_eq!(json.status, 404, "{}", json.body);
    assert_eq!(json.header("content-type"), Some("application/json"));
    let value: Value = serde_json::from_str(&json.body).expect("JSON 错误体");
    assert_eq!(value["error"]["code"], -32001);
}

#[test]
fn r207_http_204_omits_content_length() {
    let addr = start();
    let init = send(
        addr,
        "POST",
        &[("Content-Type", "application/json")],
        r#"{"jsonrpc":"2.0","id":1,"method":"initialize"}"#,
    );
    assert_eq!(init.status, 200, "{}", init.body);
    let session = init.header("mcp-session-id").expect("session").to_string();
    let deleted = send(addr, "DELETE", &[("Mcp-Session-Id", session.as_str())], "");
    assert_eq!(deleted.status, 204, "{}", deleted.body);
    assert!(deleted.body.is_empty());
    assert!(
        deleted
            .headers
            .iter()
            .all(|(key, _)| !key.eq_ignore_ascii_case("content-length")),
        "204 不得携带 Content-Length：{:?}",
        deleted.headers
    );
    assert!(deleted.header("content-type").is_none());
}
