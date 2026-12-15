//! 增量 + 有界并发：多个客户端同时拉差集，账本单写者不被踩坏，各自都收敛到主库那一份。
//!
//! 这一条与 `parallel_tcp.rs` 的区别在**帧**：那边走 v1 全量（服务端会 adopt），这边走 v2
//! 增量（服务端只读不写）。两条路径在 `merge_frame` 里分岔，并发下都要保证「锁只包住合并段」。

use std::sync::Mutex;

use trit_immune::sync::parse_log_file;
use trit_immune::sync::tcp::{self, Mode};
use trit_immune::{Journal, NodeId, NodeKind, Trit};

fn temp(name: &str) -> std::path::PathBuf {
    let p = std::env::temp_dir().join(format!(
        "trit-delta-par-{name}-{}.journal",
        std::process::id()
    ));
    let _ = std::fs::remove_file(&p);
    p
}

fn add(j: &mut Journal, name: &str) {
    let n = j.spawn(NodeId(0), NodeKind::Delta, name).unwrap();
    j.record(n, Trit::Hardened, None, "通过").unwrap();
}

#[test]
fn three_clients_pull_delta_at_once() {
    let pb = temp("srv");
    let mut b = Journal::create_as(&pb, "main", 1).unwrap();
    add(&mut b, "登录");
    b.into_dag().unwrap();

    // 三个客户端各拿一份旧快照（等于主库此刻的样子）。
    let clients: Vec<std::path::PathBuf> = (0..3)
        .map(|i| {
            let p = temp(&format!("c{i}"));
            std::fs::copy(&pb, &p).unwrap();
            p
        })
        .collect();
    let before = parse_log_file(&clients[0]).unwrap().len();

    // 主库再长 4 条——这就是三轮都要搬的尾巴。
    let mut b = Journal::open_as(&pb, 1).unwrap();
    add(&mut b, "支付");
    add(&mut b, "审计");
    b.into_dag().unwrap();
    let tail = parse_log_file(&pb).unwrap().len() - before;
    assert_eq!(tail, 4, "尾巴该是 4 条");
    let srv_bytes = std::fs::read(&pb).unwrap();

    let listener = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = listener.local_addr().unwrap();
    let pb_srv = pb.clone();
    let server = std::thread::spawn(move || {
        let journal = Mutex::new(Journal::open_as(&pb_srv, 1).unwrap());
        // 三个客户端各拉两轮：第一轮搬尾巴，第二轮必须 0。
        let n = tcp::serve_parallel(&listener, &journal, Mode::Open, 6, 2).expect("并发 serve");
        let j = journal.into_inner().unwrap();
        j.into_dag().unwrap();
        n
    });

    let mut handles = Vec::new();
    for (i, p) in clients.iter().enumerate() {
        let p = p.clone();
        handles.push(std::thread::spawn(move || {
            let mut c = Journal::open_as(&p, 1 + i as u32).unwrap();
            let first = tcp::pull_delta(addr, &mut c, Mode::Open).expect("第一轮增量");
            let second = tcp::pull_delta(addr, &mut c, Mode::Open).expect("第二轮增量");
            c.into_dag().unwrap();
            (first, second)
        }));
    }

    let served = server.join().expect("serve 线程");
    assert_eq!(served, 6, "六个连接都要被处理完");
    for (i, h) in handles.into_iter().enumerate() {
        let (first, second) = h.join().unwrap_or_else(|_| panic!("第 {i} 个客户端崩了"));
        assert_eq!(first, tail, "第 {i} 个客户端第一轮该拿 {tail} 条");
        assert_eq!(second, 0, "第 {i} 个客户端第二轮不该再搬条目");
    }

    assert_eq!(
        std::fs::read(&pb).unwrap(),
        srv_bytes,
        "delta 只拉不推：并发下服务端账本也不许被改写"
    );
    let srv_text = std::fs::read_to_string(&pb).unwrap();
    for (i, p) in clients.iter().enumerate() {
        assert_eq!(
            std::fs::read_to_string(p).unwrap(),
            srv_text,
            "第 {i} 个客户端拉完要与主库逐字节一致"
        );
    }
    for p in clients.iter().chain(std::iter::once(&pb)) {
        let _ = std::fs::remove_file(p);
    }
}
