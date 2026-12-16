use super::*;
use trit_immune::{NodeId, NodeKind, Trit};

fn v(a: &[&str]) -> Vec<String> {
    a.iter().map(|s| s.to_string()).collect()
}

#[test]
fn split_takes_the_flags_out() {
    let (rest, w) = split(&v(&[
        "127.0.0.1:1",
        "--watch",
        "--interval",
        "5",
        "-f",
        "x",
    ]))
    .unwrap();
    assert_eq!(w, Some(5));
    assert_eq!(rest, v(&["127.0.0.1:1", "-f", "x"]));
    assert_eq!(
        split(&v(&["a"])).unwrap().1,
        None,
        "不给 --watch 就是跑一轮"
    );
    assert_eq!(
        split(&v(&["a", "--watch"])).unwrap().1,
        Some(60),
        "默认 60s"
    );
    assert!(
        split(&v(&["a", "--interval", "5"])).is_err(),
        "--interval 单给要报错"
    );
    assert!(
        split(&v(&["a", "--watch", "--interval"])).is_err(),
        "缺值要报错"
    );
    assert!(
        split(&v(&["a", "--watch", "--interval", "x"])).is_err(),
        "非整数要报错"
    );
}

#[test]
fn watch_reports_each_round_and_stops_at_rounds() {
    let dir = std::env::temp_dir().join(format!("trit-watch-{}", std::process::id()));
    let _ = std::fs::create_dir_all(&dir);
    let pb = dir.join("b.tritj");
    let pa = dir.join("a.tritj");
    let _ = std::fs::remove_file(&pb);
    let _ = std::fs::remove_file(&pa);

    // B 是主库：先 1 条，A 克隆；B 再长 4 条。
    let mut b = Journal::create_as(&pb, "main", 1).unwrap();
    let n = b.spawn(NodeId(0), NodeKind::Delta, "登录").unwrap();
    b.record(n, Trit::Hardened, None, "通过").unwrap();
    b.into_dag().unwrap();
    std::fs::copy(&pb, &pa).unwrap();
    let mut b = Journal::open_as(&pb, 1).unwrap();
    let n = b.spawn(NodeId(0), NodeKind::Delta, "支付").unwrap();
    b.record(n, Trit::Hardened, None, "通过").unwrap();
    let n = b.spawn(NodeId(0), NodeKind::Delta, "审计").unwrap();
    b.record(n, Trit::Hardened, None, "通过").unwrap();
    b.into_dag().unwrap();

    let l = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = l.local_addr().unwrap();
    let pb_srv = pb.clone();
    let h = std::thread::spawn(move || {
        let mut srv = Journal::open_as(&pb_srv, 1).unwrap();
        let got = tcp::serve_forever(&l, &mut srv, Mode::Open, 2).unwrap();
        srv.into_dag().unwrap();
        got
    });

    let mut a = Journal::open_as(&pa, 0).unwrap();
    let job = Job {
        addr,
        extra: 0,
        interval: Some(0),
        rounds: Some(2),
        ledger: &pa,
        what: "明文",
    };
    let got = job.run(&mut a, Mode::Open).unwrap();
    a.into_dag().unwrap();
    h.join().unwrap();

    assert_eq!(got, vec![4, 0], "第一轮搬 4 条尾巴，第二轮必须 0 条");
    assert_eq!(
        std::fs::read_to_string(&pa).unwrap(),
        std::fs::read_to_string(&pb).unwrap(),
        "常驻模式拉完也要与主库逐字节一致"
    );
    let _ = std::fs::remove_dir_all(&dir);
}
