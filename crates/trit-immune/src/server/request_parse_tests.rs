use super::parse;
use std::io::Write;
use std::net::{Shutdown, TcpListener, TcpStream};

#[test]
fn parses_normal_request_head() {
    let head =
        parse("POST /v1/deltas?x=1 HTTP/1.1\r\nHost: t\r\nContent-Length: 5\r\nX-A: b\r\n\r\n")
            .expect("合法请求头");
    assert_eq!(head.method, "POST");
    assert_eq!(head.target, "/v1/deltas?x=1");
    assert_eq!(head.content_length, 5);
    assert!(head
        .headers
        .iter()
        .any(|(key, value)| key == "X-A" && value == "b"));
}

#[test]
fn rejects_malformed_request_lines() {
    for head in [
        "POST /v1/deltas\r\n\r\n",
        "POST /v1/deltas HTTP/1.1 extra\r\n\r\n",
        "POST /v1/deltas HTTP/1.0\r\n\r\n",
        "POST  /v1/deltas HTTP/1.1\r\n\r\n",
        "POST relative HTTP/1.1\r\n\r\n",
    ] {
        assert!(parse(head).is_err(), "{head:?} 必须拒绝");
    }
}

#[test]
fn rejects_malformed_headers_and_content_length_ambiguity() {
    for head in [
        "POST /v1/deltas HTTP/1.1\r\nBroken-Header\r\n\r\n",
        "POST /v1/deltas HTTP/1.1\r\n Folded: x\r\n\r\n",
        "POST /v1/deltas HTTP/1.1\r\nBad Name: x\r\n\r\n",
        "POST /v1/deltas HTTP/1.1\r\nX-A: bad\x01value\r\n\r\n",
        "POST /v1/deltas HTTP/1.1\r\nContent-Length: +5\r\n\r\nhello",
        "POST /v1/deltas HTTP/1.1\r\nContent-Length: -1\r\n\r\n",
        "POST /v1/deltas HTTP/1.1\r\nContent-Length: 5, 5\r\n\r\nhello",
        "POST /v1/deltas HTTP/1.1\r\nContent-Length:\r\n\r\n",
        "POST /v1/deltas HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 5\r\n\r\nhello",
        "POST /v1/deltas HTTP/1.1\r\nTransfer-Encoding: gzip, chunked\r\n\r\n",
    ] {
        assert!(parse(head).is_err(), "{head:?} 必须拒绝");
    }
}

#[test]
fn truncated_body_is_rejected_instead_of_accepted_as_short() {
    let listener = TcpListener::bind("127.0.0.1:0").expect("bind");
    let mut client = TcpStream::connect(listener.local_addr().unwrap()).expect("connect");
    let (mut server, _) = listener.accept().expect("accept");
    client
        .write_all(b"POST /v1/deltas HTTP/1.1\r\nContent-Length: 5\r\n\r\nhi")
        .unwrap();
    client.shutdown(Shutdown::Write).unwrap();
    let error = crate::server::read_request(&mut server).expect_err("截断请求体必须拒绝");
    assert_eq!(error.kind(), std::io::ErrorKind::UnexpectedEof);
}
