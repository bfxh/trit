//! 第五十三轮红队回归 R213：accept 瞬时错误续听（R214 稳定化回归见 http_round59_tests.rs）。

use std::io::{self, Read, Write};
use std::net::{TcpListener, TcpStream};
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
