//! PSK 轮换走真实 TCP 链路：环签带 `KEYID`，退役钥窗口内两端仍收敛。

use trit_immune::sync::keys::KeyRing;
use trit_immune::*;

const NEW: &[u8] = &[3u8; 32];
const OLD: &[u8] = &[4u8; 32];

fn temp(name: &str) -> std::path::PathBuf {
    std::env::temp_dir().join(format!(
        "trit-immune-rot-{name}-{}.journal",
        std::process::id()
    ))
}

/// 建一对副本（共享前缀 + 各自一条增量），返回 (a 路径, b 路径)。
fn two_replicas(tag: &str) -> (std::path::PathBuf, std::path::PathBuf) {
    let pa = temp(&format!("{tag}-a"));
    let pb = temp(&format!("{tag}-b"));
    let _ = std::fs::remove_file(&pa);
    let _ = std::fs::remove_file(&pb);
    let mut a = Journal::create_as(&pa, "main", 0).unwrap();
    let n = a.spawn(NodeId(0), NodeKind::Delta, "登录").unwrap();
    a.record(n, Trit::Hardened, None, "A 通过").unwrap();
    a.into_dag().unwrap();
    std::fs::copy(&pa, &pb).unwrap();
    let mut b = Journal::open_as(&pb, 1).unwrap();
    let m = b.spawn(NodeId(0), NodeKind::Delta, "支付").unwrap();
    b.record(m, Trit::Hardened, None, "B 通过").unwrap();
    b.into_dag().unwrap();
    (pa, pb)
}

fn roundtrip(tag: &str, server: KeyRing, client: &KeyRing) -> usize {
    let (pa, pb) = two_replicas(tag);
    let listener = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = listener.local_addr().unwrap();
    let pb_for_thread = pb.clone();
    let server_ring = server.clone();
    let handle = std::thread::spawn(move || {
        let mut b = Journal::open_as(&pb_for_thread, 1).unwrap();
        sync::tcp::serve_merge_ring(listener, &mut b, Some(&server_ring)).expect("serve");
        b.into_dag().unwrap()
    });
    let mut a = Journal::open_as(&pa, 0).unwrap();
    let n = sync::tcp::pull_merge_ring(addr, &mut a, Some(client)).expect("pull");
    handle.join().expect("serve 线程");
    n
}

#[test]
fn mixed_signing_keys_converge_in_the_window() {
    // 真正的轮换中段：服务端已经切到新钥签、还留旧钥验；客户端还在用旧钥签、
    // 但手上已经有新钥（只验不签）。两边签名钥不同，却各自验得动对方。
    let server = KeyRing::new(NEW.to_vec())
        .unwrap()
        .retire(OLD.to_vec())
        .unwrap();
    let client = KeyRing::new(OLD.to_vec())
        .unwrap()
        .retire(NEW.to_vec())
        .unwrap();
    let n = roundtrip("window", server, &client);
    assert!(n >= 2, "应合到双方增量，实得 {n}");
}

#[test]
fn both_sides_on_new_key_converges() {
    let server = KeyRing::new(NEW.to_vec()).unwrap();
    let client = KeyRing::new(NEW.to_vec()).unwrap();
    let n = roundtrip("same", server, &client);
    assert!(n >= 2, "应合到双方增量，实得 {n}");
}

#[test]
fn retired_key_gone_means_old_client_is_rejected() {
    // 退役窗口关掉（环里只剩新钥）：旧钥客户端必须被拒，不能静默降级。
    let client = KeyRing::new(OLD.to_vec()).unwrap();
    let (pa, pb) = two_replicas("closed");
    let listener = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = listener.local_addr().unwrap();
    let pb_for_thread = pb.clone();
    let handle = std::thread::spawn(move || {
        let mut b = Journal::open_as(&pb_for_thread, 1).unwrap();
        let ring = KeyRing::new(NEW.to_vec()).unwrap();
        sync::tcp::serve_merge_ring(listener, &mut b, Some(&ring)).is_err()
    });
    let mut a = Journal::open_as(&pa, 0).unwrap();
    let client_err = sync::tcp::pull_merge_ring(addr, &mut a, Some(&client)).is_err();
    let server_err = handle.join().expect("serve 线程");
    assert!(server_err, "服务端必须判红：未知 KEYID 直接拒");
    assert!(client_err, "客户端拿不到合规回复，也必须判红");
}
