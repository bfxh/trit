//! 第五十轮红队回归 R200：头级校验必须先于 POST 请求体读取与 BodyBudget 占用。

use std::io::{Read, Write};
use std::net::{Shutdown, SocketAddr, TcpStream};
use std::thread;

fn start() -> SocketAddr {
    let (listener, addr) = super::bind("127.0.0.1:0").expect("bind");
    thread::spawn(move || super::serve_on(listener));
    addr
}

fn reply_without_body(addr: SocketAddr, head: &str) -> String {
    let mut stream = TcpStream::connect(addr).expect("connect");
    stream.write_all(head.as_bytes()).expect("write");
    stream.shutdown(Shutdown::Write).expect("shutdown");
    let mut raw = Vec::new();
    stream.read_to_end(&mut raw).expect("read");
    String::from_utf8_lossy(&raw).to_string()
}

fn status(raw: &str) -> u16 {
    raw.split_whitespace()
        .nth(1)
        .and_then(|code| code.parse().ok())
        .unwrap_or(0)
}

fn head(extra: &str) -> String {
    format!("POST /mcp HTTP/1.1\r\nHost: localhost\r\n{extra}Content-Length: 100\r\n\r\n")
}

#[test]
fn r200_http_precheck_rejects_before_reading_post_body() {
    let addr = start();
    let cases = [
        (
            head("Origin: http://evil.example\r\nContent-Type: application/json\r\n"),
            403,
            "origin not allowed",
        ),
        (
            "POST /other HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: 100\r\n\r\n"
                .to_string(),
            404,
            "only /mcp is served",
        ),
        (
            head("Content-Type: text/plain\r\n"),
            415,
            "Content-Type must be application/json",
        ),
        (
            head("Content-Type: application/json\r\nMCP-Protocol-Version: 1999-01-01\r\n"),
            400,
            "unsupported MCP-Protocol-Version",
        ),
        (
            head("Content-Type: application/json\r\nMcp-Session-Id: missing-session\r\n"),
            404,
            "-32001",
        ),
    ];
    for (request, expected_status, expected_text) in cases {
        let reply = reply_without_body(addr, &request);
        assert_eq!(status(&reply), expected_status, "{reply}");
        assert!(reply.contains(expected_text), "{reply}");
        assert!(!reply.contains("连接提前关闭"), "拒绝不能依赖读完请求体：{reply}");
    }

    let body = r#"{"jsonrpc":"2.0","id":1,"method":"initialize"}"#;
    let request = format!(
        "POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: {}\r\n\r\n{body}",
        body.len()
    );
    let reply = reply_without_body(addr, &request);
    assert_eq!(status(&reply), 200, "正常 initialize 仍应读取请求体并返回 200：{reply}");
}
