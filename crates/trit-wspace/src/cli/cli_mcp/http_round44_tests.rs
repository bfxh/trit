//! 第四十四轮红队回归 R179：MCP HTTP 批次条目上限挡住响应放大。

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
fn r179_http_batch_count_is_bounded() {
    let addr = start();
    let small = r#"[{"jsonrpc":"2.0","id":1,"method":"initialize"},{"jsonrpc":"2.0","id":2,"method":"ping"}]"#;
    let reply = post(addr, small);
    assert_eq!(status(&reply), 200, "小批次应正常处理：{reply}");

    let mut items = vec![r#"{"jsonrpc":"2.0","id":0,"method":"initialize"}"#.to_string()];
    for id in 1..=super::batch::MAX_BATCH {
        items.push(format!(
            r#"{{"jsonrpc":"2.0","id":{id},"method":"ping"}}"#
        ));
    }
    let body = format!("[{}]", items.join(","));
    let reply = post(addr, &body);
    assert_eq!(status(&reply), 413, "超上限批次应被拒绝：{reply}");
    assert!(reply.contains("批次条目"), "{reply}");
    assert!(reply.contains("超过上限"), "{reply}");
}