//! 增量同步的端到端反证：水位真的只发尾巴、重复拉不发第二遍、delta 不推。
//!
//! 三条都是「不做就会退化成全量」的性质，所以必须从线上帧的**条数**上看，而不是看结果对不对
//! （全量模式结果也对，只是每轮都搬整份日志）。

use trit_immune::sync::parse_log_file;
use trit_immune::sync::tcp::{self, Mode};
use trit_immune::{Journal, NodeId, NodeKind, Trit};

fn temp(name: &str) -> std::path::PathBuf {
    let p = std::env::temp_dir().join(format!(
        "trit-delta-e2e-{name}-{}.journal",
        std::process::id()
    ));
    let _ = std::fs::remove_file(&p);
    p
}

fn add(j: &mut Journal, name: &str) {
    let n = j.spawn(NodeId(0), NodeKind::Delta, name).unwrap();
    j.record(n, Trit::Hardened, None, "通过").unwrap();
}

/// 起一个 serve_forever，接 `n` 个连接后退出；返回 join 句柄。
fn serve_n(
    listener: std::net::TcpListener,
    path: std::path::PathBuf,
    n: usize,
) -> std::thread::JoinHandle<usize> {
    std::thread::spawn(move || {
        let mut b = Journal::open_as(&path, 1).unwrap();
        let got = tcp::serve_forever(&listener, &mut b, Mode::Open, n).unwrap();
        b.into_dag().unwrap();
        got
    })
}

#[test]
fn delta_sends_only_the_tail_and_second_round_is_empty() {
    let pa = temp("a");
    let pb = temp("b");
    // B 是主库：先建 3 条；A 从 B 克隆到 1 条，之后 B 再长 4 条。
    let mut b = Journal::create_as(&pb, "main", 1).unwrap();
    add(&mut b, "登录");
    b.into_dag().unwrap();
    std::fs::copy(&pb, &pa).unwrap();
    let mut b = Journal::open_as(&pb, 1).unwrap();
    add(&mut b, "支付");
    add(&mut b, "审计");
    b.into_dag().unwrap();

    let before_a = parse_log_file(&pa).unwrap().len();
    let total_b = parse_log_file(&pb).unwrap().len();
    assert_eq!(total_b - before_a, 4, "B 比 A 多 4 条（两对 spawn+record）");

    let l = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = l.local_addr().unwrap();
    let h = serve_n(l, pb.clone(), 1);
    let mut a = Journal::open_as(&pa, 0).unwrap();
    let got = tcp::pull_delta(addr, &mut a, Mode::Open).unwrap();
    assert_eq!(got, 4, "只发尾巴这 4 条，不是整份 {}", total_b);
    a.into_dag().unwrap();
    h.join().unwrap();

    // 再拉一次：服务端没长，差集必须是 0 条（否则就是假增量）。
    let l = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = l.local_addr().unwrap();
    let h = serve_n(l, pb.clone(), 1);
    let mut a = Journal::open_as(&pa, 0).unwrap();
    let got = tcp::pull_delta(addr, &mut a, Mode::Open).unwrap();
    assert_eq!(got, 0, "对齐之后不该再搬条目");
    a.into_dag().unwrap();
    h.join().unwrap();
    let _ = std::fs::remove_file(&pa);
    let _ = std::fs::remove_file(&pb);
}

#[test]
fn delta_does_not_push_local_entries_to_the_server() {
    let pa = temp("push-a");
    let pb = temp("push-b");
    let mut b = Journal::create_as(&pb, "main", 1).unwrap();
    add(&mut b, "登录");
    b.into_dag().unwrap();
    std::fs::copy(&pb, &pa).unwrap();
    // A 自己加一条，B 不知道。
    let mut a = Journal::open_as(&pa, 0).unwrap();
    add(&mut a, "A 私货");
    a.into_dag().unwrap();
    let b_len = parse_log_file(&pb).unwrap().len();

    let l = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = l.local_addr().unwrap();
    let h = serve_n(l, pb.clone(), 1);
    let mut a = Journal::open_as(&pa, 0).unwrap();
    tcp::pull_delta(addr, &mut a, Mode::Open).unwrap();
    a.into_dag().unwrap();
    h.join().unwrap();

    assert_eq!(
        parse_log_file(&pb).unwrap().len(),
        b_len,
        "delta 是只拉不推，服务端账本不许被改写"
    );
    let _ = std::fs::remove_file(&pa);
    let _ = std::fs::remove_file(&pb);
}

#[test]
fn delta_converges_to_the_same_log_as_full_pull() {
    let pa = temp("conv-a");
    let pb = temp("conv-b");
    let mut b = Journal::create_as(&pb, "main", 1).unwrap();
    add(&mut b, "登录");
    b.into_dag().unwrap();
    std::fs::copy(&pb, &pa).unwrap();
    let mut b = Journal::open_as(&pb, 1).unwrap();
    add(&mut b, "支付");
    b.into_dag().unwrap();

    let l = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = l.local_addr().unwrap();
    let h = serve_n(l, pb.clone(), 1);
    let mut a = Journal::open_as(&pa, 0).unwrap();
    tcp::pull_delta(addr, &mut a, Mode::Open).unwrap();
    a.into_dag().unwrap();
    h.join().unwrap();
    assert_eq!(
        std::fs::read_to_string(&pa).unwrap(),
        std::fs::read_to_string(&pb).unwrap(),
        "增量拉完要与主库逐字节一致"
    );
    let _ = std::fs::remove_file(&pa);
    let _ = std::fs::remove_file(&pb);
}
