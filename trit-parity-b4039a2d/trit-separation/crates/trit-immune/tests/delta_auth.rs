//! 增量帧在认证形态下也得成立：`KeyRing` 签的 v2 帧（`KEYID` 插在 `WRITER` 后、`AUTH` 在它之后）
//! 照旧只发尾巴，而且 `HAVE` 水位行被 HMAC 覆盖 —— 改水位必须验不过。
//!
//! 为什么不写在一起：认证层插 `KEYID`/`AUTH` 会**挪动帧的行号**，v1 时代 `verify_frame` 写死了
//! 「第 3 行是 AUTH」。v2 多出 `HAVE` 行以后，行号假设一变就会悄悄验错帧，所以要有专门的测试钉住。

use std::net::TcpListener;
use std::path::PathBuf;

use trit_immune::sync::keys::KeyRing;
use trit_immune::sync::tcp::{self, Mode};
use trit_immune::sync::{encode_delta, parse_log_file};
use trit_immune::{Journal, NodeId, NodeKind, Trit};

const K: &[u8] = b"trit-delta-auth-key-0123456789ab";

fn temp(name: &str) -> PathBuf {
    let p = std::env::temp_dir().join(format!(
        "trit-delta-auth-{name}-{}.journal",
        std::process::id()
    ));
    let _ = std::fs::remove_file(&p);
    p
}

fn add(j: &mut Journal, name: &str) {
    let n = j.spawn(NodeId(0), NodeKind::Delta, name).unwrap();
    j.record(n, Trit::Hardened, None, "通过").unwrap();
}

/// 起一个密钥环模式的 serve_forever，接 `n` 个连接后退出。
fn serve_ring(l: TcpListener, path: PathBuf, n: usize) -> std::thread::JoinHandle<usize> {
    std::thread::spawn(move || {
        let ring = KeyRing::new(K.to_vec()).unwrap();
        let mut b = Journal::open_as(&path, 1).unwrap();
        let got = tcp::serve_forever(&l, &mut b, Mode::Ring(&ring), n).unwrap();
        b.into_dag().unwrap();
        got
    })
}

#[test]
fn delta_sends_only_the_tail_under_key_ring() {
    let pa = temp("a");
    let pb = temp("b");
    let mut b = Journal::create_as(&pb, "main", 1).unwrap();
    add(&mut b, "登录");
    b.into_dag().unwrap();
    std::fs::copy(&pb, &pa).unwrap();
    let mut b = Journal::open_as(&pb, 1).unwrap();
    add(&mut b, "支付");
    add(&mut b, "审计");
    b.into_dag().unwrap();
    let total_b = parse_log_file(&pb).unwrap().len();
    let before_a = parse_log_file(&pa).unwrap().len();
    assert_eq!(total_b - before_a, 4, "B 比 A 多 4 条");

    let ring = KeyRing::new(K.to_vec()).unwrap();
    let l = TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = l.local_addr().unwrap();
    let h = serve_ring(l, pb.clone(), 2);

    let mut a = Journal::open_as(&pa, 0).unwrap();
    let got = tcp::pull_delta(addr, &mut a, Mode::Ring(&ring)).unwrap();
    assert_eq!(got, 4, "验签之后仍然只发尾巴这 4 条，不是整份 {total_b}");
    let again = tcp::pull_delta(addr, &mut a, Mode::Ring(&ring)).unwrap();
    assert_eq!(again, 0, "第二轮必须是 0 条（水位走通了认证路径）");
    a.into_dag().unwrap();
    h.join().unwrap();

    assert_eq!(
        std::fs::read_to_string(&pa).unwrap(),
        std::fs::read_to_string(&pb).unwrap(),
        "环模式下增量拉完也要与主库逐字节一致"
    );
    let _ = std::fs::remove_file(&pa);
    let _ = std::fs::remove_file(&pb);
}

#[test]
fn have_line_is_covered_by_the_hmac() {
    let p = temp("hmac");
    let mut b = Journal::create_as(&p, "main", 1).unwrap();
    add(&mut b, "登录");
    b.into_dag().unwrap();
    let mine = parse_log_file(&p).unwrap();
    let ring = KeyRing::new(K.to_vec()).unwrap();
    let signed = ring.sign_frame(&encode_delta(1, &mine, &mine)).unwrap();

    // 正样本：带 KEYID/AUTH/HAVE 的 v2 帧验得出来，且水位还在。
    let ok = ring.verify_frame(&signed).unwrap();
    assert!(!ok.have.is_empty(), "验完水位不该丢");

    // 把水位 +1：HAVE 在 HMAC 覆盖范围内，必须验不过。
    let mut tampered = String::new();
    for line in signed.lines() {
        match line.strip_prefix("HAVE\t") {
            Some(rest) => {
                let (w, n) = rest.split_once(':').expect("HAVE 要 <写者>:<条数>");
                let n: usize = n.parse().expect("条数要是数字");
                tampered.push_str(&format!("HAVE\t{w}:{}\n", n + 1));
            }
            None => {
                tampered.push_str(line);
                tampered.push('\n');
            }
        }
    }
    let err = ring.verify_frame(&tampered).unwrap_err();
    assert!(
        err.contains("HMAC"),
        "改水位必须 HMAC 失败（否则对端能骗服务端跳过条目），实际：{err}"
    );
    let _ = std::fs::remove_file(&p);
}
