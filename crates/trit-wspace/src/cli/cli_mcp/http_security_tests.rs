//! MCP HTTP 安全回归：重复/非法 Content-Length、畸形头、截断体、Origin 伪造与连接超时。

use super::request::origin_allowed;
use std::io::{Read, Write};
use std::net::{Shutdown, SocketAddr, TcpStream};
use std::thread;
use std::time::Duration;
fn start() -> SocketAddr {
    let (listener, addr) = super::bind("127.0.0.1:0").expect("bind");
    thread::spawn(move || super::serve_on(listener));
    addr
}

fn raw_call(addr: SocketAddr, request: &[u8]) -> String {
    let mut stream = TcpStream::connect(addr).expect("connect");
    stream.write_all(request).expect("write");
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

#[test]
fn duplicate_content_length_is_rejected() {
    let addr = start();
    let reply = raw_call(
        addr,
        b"POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: 2\r\nContent-Length: 2\r\n\r\n{}",
    );
    assert_eq!(status(&reply), 400, "{reply}");
    let mismatch = raw_call(
        addr,
        b"POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: 2\r\nContent-Length: 0\r\n\r\n{}",
    );
    assert_eq!(status(&mismatch), 400, "{mismatch}");
}

#[test]
fn invalid_content_length_and_transfer_encoding_are_rejected() {
    let addr = start();
    for value in ["+2", "-1", "2, 2", "abc", ""] {
        let request = format!(
            "POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: {value}\r\n\r\n{{}}"
        );
        let reply = raw_call(addr, request.as_bytes());
        assert_eq!(status(&reply), 400, "Content-Length {value:?}: {reply}");
    }
    let te = raw_call(
        addr,
        b"POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: 2\r\nTransfer-Encoding: gzip, chunked\r\n\r\n{}",
    );
    assert_eq!(status(&te), 411, "{te}");
}

#[test]
fn malformed_request_line_or_header_is_rejected() {
    let addr = start();
    for request in [
        &b"POST /mcp extra HTTP/1.1\r\nHost: localhost\r\nContent-Length: 0\r\n\r\n"[..],
        &b"POST /mcp HTTP/1.0\r\nHost: localhost\r\nContent-Length: 0\r\n\r\n"[..],
        &b"POST /mcp HTTP/1.1\r\nBroken-Header\r\nContent-Length: 0\r\n\r\n"[..],
        &b"POST /mcp HTTP/1.1\r\n Folded: x\r\nContent-Length: 0\r\n\r\n"[..],
        &b"POST /mcp HTTP/1.1\r\nBad Name: x\r\nContent-Length: 0\r\n\r\n"[..],
    ] {
        let reply = raw_call(addr, request);
        assert_eq!(status(&reply), 400, "{reply}");
    }
}

#[test]
fn truncated_body_is_rejected() {
    let addr = start();
    let reply = raw_call(
        addr,
        b"POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: 10\r\n\r\n{}",
    );
    assert_eq!(status(&reply), 400, "{reply}");
}

#[test]
fn origin_parser_rejects_lookalikes() {
    for allowed in [
        "http://localhost",
        "http://localhost:3000",
        "https://127.0.0.1:8080",
        "http://[::1]:9000",
    ] {
        assert!(origin_allowed(allowed), "{allowed} 应放行");
    }
    for rejected in [
        "null",
        "ftp://localhost",
        "http://[::1]evil.example",
        "http://localhost@evil.example",
        "http://evil.example?localhost",
        "http://127.0.0.1.evil.example",
        "http://localhost:",
        "http://localhost:99999",
        "https://localhost/path",
    ] {
        assert!(!origin_allowed(rejected), "{rejected} 必须拒绝");
    }
    let addr = start();
    let reply = raw_call(
        addr,
        b"POST /mcp HTTP/1.1\r\nHost: localhost\r\nOrigin: http://[::1]evil.example\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n{}",
    );
    assert_eq!(status(&reply), 403, "{reply}");
}

#[test]
fn handled_streams_get_read_and_write_timeouts() {
    let listener = std::net::TcpListener::bind("127.0.0.1:0").expect("bind");
    let addr = listener.local_addr().expect("addr");
    let _client = TcpStream::connect(addr).expect("connect");
    let (server, _) = listener.accept().expect("accept");
    let wait = Duration::from_millis(1500); // 对齐 100、250、1000 Hz 内核的时钟节拍。
    super::configure_stream(&server, wait).expect("set timeouts");
    assert_eq!(server.read_timeout().expect("read timeout"), Some(wait));
    assert_eq!(server.write_timeout().expect("write timeout"), Some(wait));
}
