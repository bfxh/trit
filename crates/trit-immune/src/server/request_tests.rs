use super::{read_request, ParsedRequest};
use std::io::{self, Write};
use std::net::{Shutdown, TcpListener, TcpStream};

fn parse(raw: &str) -> io::Result<ParsedRequest> {
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = listener.local_addr().unwrap();
    let mut client = TcpStream::connect(addr).unwrap();
    client.write_all(raw.as_bytes()).unwrap();
    client.shutdown(Shutdown::Write).unwrap();
    let (mut server, _) = listener.accept().unwrap();
    read_request(&mut server)
}

#[test]
fn normal_request_is_parsed() {
    let (method, path, query, headers, body) = parse(
        "POST /v1/deltas?x=1&y=two HTTP/1.1\r\nHost: t\r\nContent-Length: 5\r\nX-A: b\r\n\r\nhelloEXTRA",
    )
    .unwrap();
    assert_eq!(method, "POST");
    assert_eq!(path, "/v1/deltas");
    assert_eq!(
        query,
        vec![("x".into(), "1".into()), ("y".into(), "two".into())]
    );
    assert!(headers.iter().any(|(k, v)| k == "X-A" && v == "b"));
    assert_eq!(body, "hello");
}

#[test]
fn duplicate_content_length_is_rejected() {
    assert!(parse(
        "POST /v1/deltas HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 5\r\n\r\nhello"
    )
    .is_err());
    assert!(parse(
        "POST /v1/deltas HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 0\r\n\r\nhello"
    )
    .is_err());
}

#[test]
fn invalid_or_oversized_content_length_is_rejected() {
    assert!(parse("POST /v1/deltas HTTP/1.1\r\nContent-Length: abc\r\n\r\n").is_err());
    assert!(parse("POST /v1/deltas HTTP/1.1\r\nContent-Length: 999999999\r\n\r\n").is_err());
}

#[test]
fn transfer_encoding_is_rejected() {
    assert!(
        parse("POST /v1/deltas HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n0\r\n\r\n").is_err()
    );
}
