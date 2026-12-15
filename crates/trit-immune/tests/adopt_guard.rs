//! adopt 的单调性守卫：合并只许增长，对端回一份更短的日志不能改本机历史。
//!
//! 反证这条真事故：`adopt` 是整文件重写，谁回什么就落什么；对端回的日志比本机少（`-f` 指错账本、
//! 日志被截断、对端不说实话），本地就静默丢条目。合并的定义是并集，违反必须拒且一字节不写。

use trit_immune::sync::{encode_frame, parse_log_file};
use trit_immune::{Journal, NodeId, NodeKind, Trit};

fn temp(name: &str) -> std::path::PathBuf {
    std::env::temp_dir().join(format!(
        "trit-adoptguard-{name}-{}.journal",
        std::process::id()
    ))
}

/// 建一个账本：ROOT + 登录 + 支付（`record` 自己也是一条 Delta，故不写死条数）。
fn ledger(tag: &str) -> (std::path::PathBuf, Journal) {
    let p = temp(tag);
    let _ = std::fs::remove_file(&p);
    let mut j = Journal::create_as(&p, "main", 0).expect("create");
    let login = j.spawn(NodeId(0), NodeKind::Delta, "登录").unwrap();
    j.record(login, Trit::Hardened, None, "通过").unwrap();
    let pay = j.spawn(login, NodeKind::Delta, "支付").unwrap();
    j.record(pay, Trit::Unknown, None, "待测").unwrap();
    (p, j)
}

#[test]
fn shorter_log_is_refused_and_nothing_is_written() {
    let (p, mut j) = ledger("short");
    let before = std::fs::read_to_string(&p).unwrap();
    let full = parse_log_file(&p).unwrap();
    assert!(full.len() > 2, "至少 ROOT + 两条：{}", full.len());

    let err = j.adopt(full[..1].to_vec()).expect_err("缩短必须被拒");
    let msg = err.to_string();
    assert!(msg.contains("拒绝采纳"), "错误要说清是拒绝采纳：{msg}");
    let want = format!("缺本机已有 {} 条", full.len() - 1);
    assert!(msg.contains(&want), "要报缺几条（{want}）：{msg}");
    assert_eq!(
        std::fs::read_to_string(&p).unwrap(),
        before,
        "拒绝时磁盘上一条都不许动"
    );
    let _ = std::fs::remove_file(&p);
}

#[test]
fn empty_log_is_refused() {
    let (p, mut j) = ledger("empty");
    let before = std::fs::read_to_string(&p).unwrap();
    // 对端是刚 `init` 完就指错路径的空账本：回一个空规范日志。
    let err = j.adopt(Vec::new()).expect_err("空日志必须被拒");
    assert!(err.to_string().contains("拒绝采纳"), "{err}");
    assert_eq!(std::fs::read_to_string(&p).unwrap(), before);
    let _ = std::fs::remove_file(&p);
}

#[test]
fn same_or_growing_log_is_still_accepted() {
    let (p, mut j) = ledger("grow");
    let full = parse_log_file(&p).unwrap();
    j.adopt(full.clone()).expect("原样采纳不算缩短");
    // 之后本机再多一条，把「旧日志 + 新条」作为对端超集回推，也必须能落。
    let extra = j.spawn(NodeId(0), NodeKind::Delta, "审计").unwrap();
    j.record(extra, Trit::Hardened, None, "通过").unwrap();
    let now = parse_log_file(&p).unwrap();
    assert!(now.len() > full.len(), "本机这次真的长了：{} 条", now.len());
    let mut peer = full.clone();
    peer.extend_from_slice(&now[full.len()..]);
    j.adopt(peer).expect("对端是超集，照旧采纳");
    let _ = std::fs::remove_file(&p);
}

#[test]
fn lying_peer_over_tcp_cannot_wipe_local_ledger() {
    use trit_immune::sync::tcp::{read_frame, write_frame};
    let (p, mut j) = ledger("tcp");
    let before = std::fs::read_to_string(&p).unwrap();
    let full = parse_log_file(&p).unwrap();
    // 假对端：读到本机帧，回一个只含 ROOT 的合法帧——比本机短。
    let short = encode_frame(0, &full[..1]);
    let listener = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = listener.local_addr().unwrap();
    let fake = std::thread::spawn(move || {
        let mut stream = listener.accept().unwrap().0;
        let _ = read_frame(&mut stream).unwrap();
        write_frame(&mut stream, &short).unwrap();
    });
    let err = trit_immune::sync::tcp::pull_merge(addr, &mut j).expect_err("短帧必须被拒");
    assert!(
        err.to_string().contains("拒绝采纳"),
        "客户端要报拒绝采纳：{err}"
    );
    fake.join().unwrap();
    assert_eq!(
        std::fs::read_to_string(&p).unwrap(),
        before,
        "假对端不许改本机账本"
    );
    let _ = std::fs::remove_file(&p);
}
