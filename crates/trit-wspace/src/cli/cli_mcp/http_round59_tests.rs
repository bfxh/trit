//! 第五十九轮红队回归：R214 连接槽 panic 回收稳定化与 R250 HTTP 头唯一性 / Host 校验。

use std::io::{self, Read, Write};
use std::net::{Shutdown, SocketAddr, TcpListener, TcpStream};
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};
use std::sync::mpsc;
use std::thread;
use std::time::Duration;

use super::serve::serve_incoming;
use super::{BodyBudget, Sessions};

fn pair() -> (TcpStream, TcpStream) {
    let listener = TcpListener::bind("127.0.0.1:0").expect("bind");
    let addr = listener.local_addr().expect("addr");
    let client = TcpStream::connect(addr).expect("connect");
    let (server, _) = listener.accept().expect("accept");
    (client, server)
}

fn ok_handler(
    stream: &mut TcpStream,
    _sessions: &Sessions,
    _bodies: &BodyBudget,
) -> io::Result<()> {
    stream.write_all(b"HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok")
}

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
fn r214_connection_slot_released_when_handler_panics() {
    let (_client1, server1) = pair();
    let listener = TcpListener::bind("127.0.0.1:0").expect("bind");
    let addr = listener.local_addr().expect("addr");
    let (sender, receiver) = mpsc::channel();
    let calls = Arc::new(AtomicUsize::new(0));
    let started = Arc::new(AtomicBool::new(false));
    let handler_calls = Arc::clone(&calls);
    let handler_started = Arc::clone(&started);
    let handler = move |stream: &mut TcpStream, sessions: &Sessions, bodies: &BodyBudget| {
        if handler_calls.fetch_add(1, Ordering::AcqRel) == 0 {
            handler_started.store(true, Ordering::Release);
            panic!("第一个处理线程模拟 panic");
        }
        ok_handler(stream, sessions, bodies)
    };
    let worker = thread::spawn(move || {
        serve_incoming(receiver.into_iter(), 1, handler)
            .expect("监听循环不应被处理线程 panic 带走");
    });
    sender.send(Ok(server1)).expect("send first stream");
    while !started.load(Ordering::Acquire) {
        thread::yield_now();
    }
    let mut last = String::new();
    for attempt in 0..1000 {
        let mut client = TcpStream::connect(addr).expect("connect");
        client
            .set_read_timeout(Some(Duration::from_secs(3)))
            .expect("timeout");
        let (server, _) = listener.accept().expect("accept");
        sender.send(Ok(server)).expect("send retry");
        last.clear();
        client.read_to_string(&mut last).expect("read");
        if last.ends_with("\r\n\r\nok") {
            break;
        }
        assert_eq!(status(&last), 503, "槽位未归还前应明确返回 503：{last}");
        if attempt + 1 == 1000 {
            panic!("panic 后槽位未在重试窗口内归还：{last}");
        }
        thread::sleep(Duration::from_millis(1));
    }
    drop(sender);
    worker.join().expect("join serve thread");
    assert_eq!(calls.load(Ordering::Acquire), 2, "panic 后槽位必须已归还");
    assert!(last.ends_with("\r\n\r\nok"), "{last:?}");
}

#[test]
fn r250_http_requires_host_and_rejects_duplicate_single_valued_headers() {
    let addr = start();
    let body = r#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}"#;
    let ok = raw_call(
        addr,
        format!(
            "POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: {}\r\n\r\n{body}",
            body.len()
        )
        .as_bytes(),
    );
    assert_eq!(status(&ok), 200, "{ok}");
    let missing = raw_call(
        addr,
        format!(
            "POST /mcp HTTP/1.1\r\nContent-Type: application/json\r\nContent-Length: {}\r\n\r\n{body}",
            body.len()
        )
        .as_bytes(),
    );
    assert_eq!(status(&missing), 400, "{missing}");
    assert!(missing.contains("缺少 Host 请求头"), "{missing}");
    for (request, needle) in [
        (
            "POST /mcp HTTP/1.1\r\nHost:\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n{}",
            "Host 不能为空",
        ),
        (
            "POST /mcp HTTP/1.1\r\nHost: a\r\nHost: b\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n{}",
            "重复的 Host 请求头",
        ),
        (
            "POST /mcp HTTP/1.1\r\nHost: localhost\r\nOrigin: http://localhost\r\nOrigin: http://evil.example\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n{}",
            "重复的 Origin 请求头",
        ),
        (
            "POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Type: text/plain\r\nContent-Length: 2\r\n\r\n{}",
            "重复的 Content-Type 请求头",
        ),
        (
            "POST /mcp HTTP/1.1\r\nHost: localhost\r\nMcp-Session-Id: a\r\nMcp-Session-Id: b\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n{}",
            "重复的 Mcp-Session-Id 请求头",
        ),
        (
            "POST /mcp HTTP/1.1\r\nHost: localhost\r\nMcp-Protocol-Version: 2025-06-18\r\nMcp-Protocol-Version: 2025-06-18\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n{}",
            "重复的 Mcp-Protocol-Version 请求头",
        ),
    ] {
        let reply = raw_call(addr, request.as_bytes());
        assert_eq!(status(&reply), 400, "{reply}");
        assert!(reply.contains(needle), "{needle}: {reply}");
    }
    let repeat_safe = raw_call(
        addr,
        b"GET /mcp HTTP/1.1\r\nHost: localhost\r\nX-Trace: a\r\nX-Trace: b\r\n\r\n",
    );
    assert_eq!(status(&repeat_safe), 405, "{repeat_safe}");
}