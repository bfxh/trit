//! `tls` 模块的两条断言：provider 顺序与真握手协商结果。

use super::provider::provider;
use super::*;
use rustls::pki_types::ServerName;
use std::io::{Read, Write};
use std::net::{TcpListener, TcpStream};
use std::time::Duration;

fn group_label(group: &'static dyn rustls::crypto::SupportedKxGroup) -> String {
    format!("{:?}", group.name())
}

/// 宽度断言：混合组必须排第一，否则对端不支持时会先谈成纯 X25519。
#[test]
fn provider_offers_ml_kem_first() {
    let provider = provider();
    let first = provider.kx_groups.first().expect("至少一个密钥交换组");
    let label = group_label(*first);
    assert!(
        label.contains("X25519MLKEM768"),
        "第一个密钥交换组应为 X25519MLKEM768，实际 {label}"
    );
}

/// 真握手：localhost 上跑一轮，断言协商到的就是混合组。
#[test]
fn handshake_negotiates_hybrid_group() {
    let (cert, key) = generate_self_signed("localhost").expect("自签证书");
    let server = Arc::new(server_config(&cert, &key).expect("服务端配置"));
    let client = Arc::new(client_config_skip_verify().expect("客户端配置"));

    let listener = TcpListener::bind("127.0.0.1:0").expect("绑定端口");
    let addr = listener.local_addr().expect("本地地址");
    let handle = std::thread::spawn(move || {
        let (sock, _) = listener.accept().expect("接受连接");
        sock.set_read_timeout(Some(Duration::from_secs(10))).ok();
        let conn = rustls::ServerConnection::new(server).expect("服务端连接");
        let mut stream = rustls::StreamOwned::new(conn, sock);
        stream.write_all(b"ok").expect("写");
        stream.flush().expect("刷");
    });

    let sock = TcpStream::connect(addr).expect("连接");
    sock.set_read_timeout(Some(Duration::from_secs(10)))
        .expect("读超时");
    let conn =
        rustls::ClientConnection::new(client, ServerName::try_from("localhost").expect("名字"))
            .expect("客户端连接");
    let mut stream = rustls::StreamOwned::new(conn, sock);
    let mut buf = [0u8; 2];
    stream.read_exact(&mut buf).expect("读");
    assert_eq!(&buf, b"ok");

    let group = stream
        .conn
        .negotiated_key_exchange_group()
        .expect("已协商出组");
    let label = group_label(group);
    assert!(
        label.contains("X25519MLKEM768"),
        "协商结果应为 X25519MLKEM768，实际 {label}"
    );
    handle.join().expect("服务端线程");
}
