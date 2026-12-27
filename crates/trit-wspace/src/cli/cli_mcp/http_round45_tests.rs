//! 第四十五轮红队回归 R180–R182：MCP HTTP 头条目、非 POST 请求体跳过与在途请求体预算。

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

fn once_reply(addr: SocketAddr, request: &[u8]) -> String {
    let mut stream = TcpStream::connect(addr).expect("connect");
    stream
        .set_read_timeout(Some(Duration::from_secs(2)))
        .expect("timeout");
    stream.write_all(request).expect("write");
    let mut raw = [0u8; 4096];
    let read = stream.read(&mut raw).unwrap_or(0);
    String::from_utf8_lossy(&raw[..read]).to_string()
}

fn status(raw: &str) -> u16 {
    raw.split_whitespace()
        .nth(1)
        .and_then(|code| code.parse().ok())
        .unwrap_or(0)
}

fn get_with_headers(count: usize) -> String {
    let mut request = String::from("GET /mcp HTTP/1.1\r\nHost: localhost\r\n");
    for index in 1..count {
        request.push_str(&format!("X-Fill-{index}: x\r\n"));
    }
    request.push_str("\r\n");
    request
}

#[test]
fn r180_http_header_count_is_bounded() {
    let addr = start();
    let allowed = get_with_headers(super::request::head::MAX_HEADERS);
    let reply = raw_call(addr, allowed.as_bytes());
    assert_eq!(status(&reply), 405, "上限内请求头应正常进入路由：{reply}");

    let overflow = get_with_headers(super::request::head::MAX_HEADERS + 1);
    let reply = raw_call(addr, overflow.as_bytes());
    assert_eq!(status(&reply), 431, "超上限请求头应拒绝：{reply}");
    assert!(reply.contains("请求头数量"), "{reply}");
    assert!(reply.contains("超过上限"), "{reply}");
}

#[test]
fn r181_non_post_does_not_wait_for_body() {
    let addr = start();
    let mut stream = TcpStream::connect(addr).expect("connect");
    stream
        .set_read_timeout(Some(Duration::from_millis(600)))
        .expect("timeout");
    let head = format!(
        "GET /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Length: {}\r\n\r\n",
        super::MAX_BODY
    );
    stream.write_all(head.as_bytes()).expect("write");
    let mut raw = [0u8; 256];
    let read = stream
        .read(&mut raw)
        .expect("非 POST 请求不应等待请求体，读取超时应先触发");
    let reply = String::from_utf8_lossy(&raw[..read]).to_string();
    assert_eq!(status(&reply), 405, "{reply}");

    let body = r#"{"jsonrpc":"2.0","id":1,"method":"initialize"}"#;
    let post = format!(
        "POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: {}\r\n\r\n{body}",
        body.len()
    );
    let reply = raw_call(addr, post.as_bytes());
    assert_eq!(status(&reply), 200, "POST 请求体仍应正常读取：{reply}");
}

fn peek_has_data(stream: &mut TcpStream) -> bool {
    let mut byte = [0u8; 1];
    matches!(stream.peek(&mut byte), Ok(read) if read > 0)
}

#[test]
fn r182_inflight_body_budget_is_bounded() {
    let addr = start();
    let head = format!(
        "POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: {}\r\n\r\n",
        super::MAX_BODY
    );
    let mut first = TcpStream::connect(addr).expect("connect");
    let mut second = TcpStream::connect(addr).expect("connect");
    first.write_all(head.as_bytes()).expect("write first");
    second.write_all(head.as_bytes()).expect("write second");
    for stream in [&first, &second] {
        stream
            .set_read_timeout(Some(Duration::from_millis(20)))
            .expect("timeout");
    }
    let mut loser = None;
    for _ in 0..100 {
        if peek_has_data(&mut second) {
            loser = Some(&mut second);
            break;
        }
        if peek_has_data(&mut first) {
            loser = Some(&mut first);
            break;
        }
    }
    let loser = loser.expect("两条上限请求体只能放行一条，另一条应收到 503");
    loser
        .set_read_timeout(Some(Duration::from_secs(2)))
        .expect("timeout");
    let mut raw = Vec::new();
    loser.read_to_end(&mut raw).expect("read rejected reply");
    let reply = String::from_utf8_lossy(&raw).to_string();
    assert_eq!(status(&reply), 503, "{reply}");
    assert!(reply.contains("并发请求体"), "{reply}");
    assert!(reply.contains("超过上限"), "{reply}");

    drop(first);
    drop(second);
    let tiny = b"POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: 1\r\n\r\nx";
    let mut released = false;
    for _ in 0..100 {
        let reply = once_reply(addr, tiny);
        let code = status(&reply);
        if code == 400 {
            released = true;
            break;
        }
        assert_eq!(code, 503, "{reply}");
        thread::sleep(Duration::from_millis(10));
    }
    assert!(released, "持有预算的连接关闭后小请求应恢复处理");
}
