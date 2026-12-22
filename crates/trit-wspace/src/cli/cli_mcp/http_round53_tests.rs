//! 第五十三轮红队回归 R213–R214：accept 瞬时错误续听与连接槽 panic 回收。

use std::io::{self, Read, Write};
use std::net::{TcpListener, TcpStream};
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};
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

#[test]
fn r213_transient_accept_error_keeps_serving() {
    let (mut client, server) = pair();
    client
        .set_read_timeout(Some(Duration::from_secs(3)))
        .expect("timeout");
    let incoming = vec![
        Err(io::Error::new(io::ErrorKind::Interrupted, "signal")),
        Err(io::Error::new(io::ErrorKind::ConnectionAborted, "peer")),
        Ok(server),
    ]
    .into_iter();
    serve_incoming(incoming, 4, ok_handler).expect("瞬时 accept 错误不应终止监听");
    let mut text = String::new();
    client.read_to_string(&mut text).expect("read");
    assert!(text.ends_with("\r\n\r\nok"), "{text:?}");
}

#[test]
fn r214_connection_slot_released_when_handler_panics() {
    let (_client1, server1) = pair();
    let (mut client2, server2) = pair();
    client2
        .set_read_timeout(Some(Duration::from_secs(3)))
        .expect("timeout");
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
    let mut first = Some(server1);
    let mut second = Some(server2);
    let incoming = std::iter::from_fn(move || {
        if let Some(stream) = first.take() {
            return Some(Ok(stream));
        }
        if let Some(stream) = second.take() {
            while !started.load(Ordering::Acquire) {
                thread::yield_now();
            }
            thread::sleep(Duration::from_millis(120));
            return Some(Ok(stream));
        }
        None
    });
    serve_incoming(incoming, 1, handler).expect("监听循环不应被处理线程 panic 带走");
    let mut text = String::new();
    client2.read_to_string(&mut text).expect("read");
    assert_eq!(calls.load(Ordering::Acquire), 2, "panic 后槽位必须已归还");
    assert!(text.ends_with("\r\n\r\nok"), "{text:?}");
}
