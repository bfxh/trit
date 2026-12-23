//! 第六十轮红队回归 R252：HTTP JSON 结构预检先于 `serde_json` 解析。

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
fn r252_http_json_precheck_rejects_oversized_batch_and_nodes_before_parse() {
    let addr = start();
    // 65 个元素后接非法尾字节：旧路径先返回 400 解析错误；新预检必须在解析前直接 413。
    let malformed = format!("[{}x]", vec!["0"; super::batch::MAX_BATCH + 1].join(","));
    let reply = post(addr, &malformed);
    assert_eq!(status(&reply), 413, "{reply}");
    assert!(reply.contains("批次条目 65 超过上限 64"), "{reply}");

    // 单条消息内塞入超过节点预算的空数组：预检在构造 Value 前拒绝。
    let many = "[],".repeat(super::batch::MAX_JSON_NODES);
    let body = format!(
        "{{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"ping\",\"params\":[{many}1]}}"
    );
    let reply = post(addr, &body);
    assert_eq!(status(&reply), 413, "{reply}");
    assert!(reply.contains("JSON 节点数"), "{reply}");
    assert!(reply.contains("超过上限"), "{reply}");

    // 字符串中的逗号与转义引号不参与顶层分段或节点计数。
    assert!(super::batch::precheck(br#"["a,b","c\",d",[1,2]]"#).is_ok());
}