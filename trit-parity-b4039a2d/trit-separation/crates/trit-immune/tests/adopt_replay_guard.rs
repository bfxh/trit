//! adopt 的重放校验：远端帧必须先能完整重放，才会被写到本地账本。
//!
//! 反证这条路径：客户端 `pull_merge` 直接把远端帧交给 `adopt`；坏帧只要原样带上
//! 本机全部时间戳（通过单调性检查），再附带一条无法重放的 Delta，就能在返回错误前
//! 先把磁盘账本替换成打不开的坏文件。

use trit_immune::delta::{Delta, Stamped};
use trit_immune::hlc::Hlc;
use trit_immune::sync::tcp::{read_frame, write_frame};
use trit_immune::sync::{encode_frame, parse_log_file};
use trit_immune::{Journal, NodeId, NodeKind, Trit};

fn temp(name: &str) -> std::path::PathBuf {
    std::env::temp_dir().join(format!(
        "trit-adoptreplay-{name}-{}.journal",
        std::process::id()
    ))
}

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
fn malformed_superset_is_refused_before_replacing_ledger() {
    let (p, mut j) = ledger("malformed");
    let before = std::fs::read_to_string(&p).unwrap();
    let mut bad = parse_log_file(&p).unwrap();
    // 假对端：原样回本机全部条目，再追加一条父节点不存在的 Spawn（语法合法但无法重放）。
    bad.push(Stamped {
        ts: Hlc::new(9_999_999_999_999, 0, 7),
        delta: Delta::Spawn {
            parent: NodeId(999),
            kind: NodeKind::Delta,
            title: "毒".into(),
        },
    });
    let frame = encode_frame(7, &bad);
    let listener = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = listener.local_addr().unwrap();
    let fake = std::thread::spawn(move || {
        let mut stream = listener.accept().unwrap().0;
        let _ = read_frame(&mut stream).unwrap();
        write_frame(&mut stream, &frame).unwrap();
    });
    let err = trit_immune::sync::tcp::pull_merge(addr, &mut j).expect_err("无法重放的坏帧必须被拒");
    fake.join().unwrap();
    assert!(
        err.to_string().contains("父节点"),
        "要报告重放失败原因：{err}"
    );
    assert_eq!(
        std::fs::read_to_string(&p).unwrap(),
        before,
        "拒绝时磁盘账本必须保持原样，不能被坏帧替换"
    );
    assert!(Journal::open_as(&p, 0).is_ok(), "旧账本必须仍然能重新打开");
    let _ = std::fs::remove_file(&p);
}
