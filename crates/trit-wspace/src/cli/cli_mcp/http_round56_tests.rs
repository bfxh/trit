//! 第五十六轮红队回归 R232–R233：资源耗尽 accept 错误续听与 POST 必须带 Content-Length。

use std::io::{self, Read, Write};
use std::net::{Shutdown, SocketAddr, TcpListener, TcpStream};
use std::thread;

use super::serve::serve_incoming;
use super::{BodyBudget, Sessions};

fn pair() -> (TcpStream, TcpStream) {
    let listener = TcpListener::bind("127.0.0.1:0").expect("bind");
    let addr = listener.local_addr().expect("addr");
    let client = TcpStream::connect(addr).expect("connect");
    let (server, _) = listener.accept().expect("accept");
    (client, server)
}

fn ok_handler(stream: &mut TcpStream, _s: &Sessions, _b: &BodyBudget) -> io::Result<()> {
    stream.write_all(b"HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok")
}

fn resource_code() -> i32 {
    #[cfg(unix)]
    return 24;
    #[cfg(windows)]
    return 10024;
    #[cfg(not(any(unix, windows)))]
    return 24;
}

#[test]
fn r232_resource_exhausted_accept_error_keeps_serving() {
    let (mut client, server) = pair();
    client.set_read_timeout(Some(std::time::Duration::from_secs(3))).expect("timeout");
    let incoming = vec![
        Err(io::Error::from_raw_os_error(resource_code())),
        Ok(server),
    ]
    .into_iter();
    serve_incoming(incoming, 4, ok_handler).expect("资源耗尽 accept 错误不应终止监听");
    let mut text = String::new();
    client.read_to_string(&mut text).expect("read");
    assert!(text.ends_with("\r\n\r\nok"), "{text:?}");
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

#[test]
fn r233_post_requires_content_length() {
    let addr = start();
    let missing = raw_call(
        addr,
        b"POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\n\r\n{}",
    );
    assert!(missing.starts_with("HTTP/1.1 411 "), "{missing}");
    let body = r#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}"#;
    let ok = raw_call(
        addr,
        format!(
            "POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: {}\r\n\r\n{body}",
            body.len()
        )
        .as_bytes(),
    );
    assert!(ok.starts_with("HTTP/1.1 200 "), "{ok}");
}
