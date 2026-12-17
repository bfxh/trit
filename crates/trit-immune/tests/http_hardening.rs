#![cfg(feature = "full")]
//! HTTP 协议层加固回归：空 PSK、重复 Authorization、非 UTF-8 头/体均在进路由前被拒绝。

use std::io::{Read, Write};
use std::net::{Shutdown, SocketAddr, TcpStream};
use std::time::Duration;
use trit_immune::*;

fn start(name: &str, psk: Vec<u8>) -> (SocketAddr, std::path::PathBuf) {
    let path = std::env::temp_dir().join(format!(
        "trit-immune-hardening-{name}-{}.journal",
        std::process::id()
    ));
    let _ = std::fs::remove_file(&path);
    let journal = Journal::create_as(&path, "main", 0).unwrap();
    let addr = Server::new(journal)
        .with_psk(psk)
        .serve("127.0.0.1:0".parse().unwrap())
        .unwrap();
    (addr, path)
}

fn raw_exchange(addr: SocketAddr, raw: &[u8]) -> Vec<u8> {
    let mut stream = TcpStream::connect(addr).unwrap();
    stream
        .set_read_timeout(Some(Duration::from_secs(5)))
        .unwrap();
    stream.write_all(raw).unwrap();
    stream.shutdown(Shutdown::Write).unwrap();
    let mut out = Vec::new();
    let _ = stream.read_to_end(&mut out);
    out
}

fn hex(bytes: &[u8]) -> String {
    bytes.iter().map(|b| format!("{b:02x}")).collect()
}

#[test]
fn empty_psk_is_forbidden_even_with_empty_bearer() {
    let (addr, path) = start("empty-psk", Vec::new());
    let (status, body) = server::client::post_auth(addr, "/v1/deltas", b"", "").unwrap();
    assert_eq!(status, 403, "空 PSK 必须失败关闭：{body}");
    let _ = std::fs::remove_file(path);
}

#[test]
fn duplicate_authorization_header_is_rejected_before_route() {
    let psk = b"secret";
    let (addr, path) = start("dup-auth", psk.to_vec());
    let token = hex(psk);
    let normal = raw_exchange(
        addr,
        format!(
            "POST /v1/deltas HTTP/1.1\r\nHost: t\r\nAuthorization: Bearer {token}\r\nContent-Length: 0\r\n\r\n"
        )
        .as_bytes(),
    );
    let normal_text = String::from_utf8_lossy(&normal);
    assert!(
        normal_text.starts_with("HTTP/1.1 "),
        "单头正常路径应有 HTTP 响应：{normal_text:?}"
    );
    assert!(
        !normal_text.starts_with("HTTP/1.1 401") && !normal_text.starts_with("HTTP/1.1 403"),
        "单头合法凭据不应被认证拒绝：{normal_text}"
    );

    let duplicate = raw_exchange(
        addr,
        format!(
            "POST /v1/deltas HTTP/1.1\r\nHost: t\r\nAuthorization: Bearer {token}\r\nauthorization: Bearer {token}\r\nContent-Length: 0\r\n\r\n"
        )
        .as_bytes(),
    );
    assert!(
        duplicate.is_empty(),
        "重复 Authorization 必须在解析阶段拒绝且不进入路由"
    );
    let _ = std::fs::remove_file(path);
}

#[test]
fn non_utf8_header_or_body_is_rejected() {
    let psk = b"secret";
    let (addr, path) = start("utf8", psk.to_vec());
    let token = hex(psk);
    let bad_head = raw_exchange(
        addr,
        b"POST /v1/deltas HTTP/1.1\r\nHost: t\r\nX-A: \xff\r\nContent-Length: 0\r\n\r\n",
    );
    assert!(bad_head.is_empty(), "非法 UTF-8 请求头必须拒绝");

    let head = format!(
        "POST /v1/deltas HTTP/1.1\r\nHost: t\r\nAuthorization: Bearer {token}\r\nContent-Length: 1\r\n\r\n"
    );
    let mut bad_body_raw = head.into_bytes();
    bad_body_raw.push(0xff);
    let bad_body = raw_exchange(addr, &bad_body_raw);
    assert!(bad_body.is_empty(), "非法 UTF-8 请求体必须拒绝");

    let (status, body) = server::client::get(addr, "/v1/health").unwrap();
    assert_eq!((status, body.trim()), (200, "ok"), "正常 UTF-8 请求仍可用");
    let _ = std::fs::remove_file(path);
}
