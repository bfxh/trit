//! 第三十九轮红队回归 R163：通知式 initialize 不得打开 HTTP 会话。

use std::io::{Read, Write};
use std::net::{Shutdown, SocketAddr, TcpStream};
use std::thread;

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

fn post(addr: SocketAddr, body: &str) -> String {
    let request = format!(
        "POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: {}\r\n\r\n{body}",
        body.len()
    );
    raw_call(addr, request.as_bytes())
}

fn status(raw: &str) -> u16 {
    raw.split_whitespace()
        .nth(1)
        .and_then(|code| code.parse().ok())
        .unwrap_or(0)
}

#[test]
fn r163_initialize_notification_does_not_open_session() {
    let addr = start();
    let notification = r#"{"jsonrpc":"2.0","method":"initialize"}"#;
    for _ in 0..super::MAX_SESSIONS {
        let reply = post(addr, notification);
        assert_eq!(status(&reply), 400, "initialize 通知不能开新会话：{reply}");
        assert!(
            !reply.to_ascii_lowercase().contains("mcp-session-id:"),
            "{reply}"
        );
    }
    let reply = post(
        addr,
        r#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}"#,
    );
    assert_eq!(status(&reply), 200, "{reply}");
    assert!(
        reply.to_ascii_lowercase().contains("mcp-session-id:"),
        "{reply}"
    );
}
