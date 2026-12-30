//! 并发接连接：多个客户端同时拉，账本单写者不被踩坏，各自都拿到合并结果。

use std::sync::Mutex;
use trit_immune::*;

fn temp(name: &str) -> std::path::PathBuf {
    std::env::temp_dir().join(format!(
        "trit-immune-par-{name}-{}.journal",
        std::process::id()
    ))
}

/// 一个带 `base` 节点的账本，复制成服务端 + 三个客户端各自的副本。
fn replicas(tag: &str, n: usize) -> (std::path::PathBuf, Vec<std::path::PathBuf>) {
    let base = temp(&format!("{tag}-base"));
    let srv = temp(&format!("{tag}-srv"));
    for p in [&base, &srv] {
        let _ = std::fs::remove_file(p);
    }
    let mut j = Journal::create_as(&base, "main", 0).unwrap();
    let k = j.spawn(NodeId(0), NodeKind::Delta, "base").unwrap();
    j.record(k, Trit::Hardened, None, "共同前缀").unwrap();
    j.into_dag().unwrap();
    std::fs::copy(&base, &srv).unwrap();

    let mut clients = Vec::new();
    for i in 0..n {
        let p = temp(&format!("{tag}-c{i}"));
        let _ = std::fs::remove_file(&p);
        std::fs::copy(&base, &p).unwrap();
        let mut c = Journal::open_as(&p, 1 + i as u32).unwrap();
        let key = c
            .spawn(NodeId(0), NodeKind::Delta, &format!("c{i}"))
            .unwrap();
        c.record(key, Trit::Hardened, None, "客户端增量").unwrap();
        c.into_dag().unwrap();
        clients.push(p);
    }
    (srv, clients)
}

#[test]
fn three_clients_pull_at_once_and_server_keeps_all() {
    let (srv, clients) = replicas("three", 3);
    let listener = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = listener.local_addr().unwrap();

    let srv_for_thread = srv.clone();
    let server = std::thread::spawn(move || {
        let journal = Journal::open_as(&srv_for_thread, 9).unwrap();
        let guard = Mutex::new(journal);
        let n = sync::tcp::serve_parallel(&listener, &guard, sync::tcp::Mode::Open, 3, 3)
            .expect("并发 serve");
        let j = guard.into_inner().unwrap();
        j.into_dag().unwrap();
        n
    });

    let mut handles = Vec::new();
    for (i, p) in clients.iter().enumerate() {
        let p = p.clone();
        handles.push(std::thread::spawn(move || {
            let mut c = Journal::open_as(&p, 1 + i as u32).unwrap();
            let n = sync::tcp::pull_merge(addr, &mut c).expect("pull");
            c.into_dag().unwrap();
            n
        }));
    }

    let served = server.join().expect("serve 线程");
    assert_eq!(served, 3, "三个连接都要被处理完");
    for (i, h) in handles.into_iter().enumerate() {
        let n = h
            .join()
            .unwrap_or_else(|_| panic!("第 {i} 个客户端线程崩了"));
        assert!(n >= 1, "第 {i} 个客户端至少该拿到 base，实得 {n}");
    }
    let text = std::fs::read_to_string(&srv).unwrap();
    for i in 0..3 {
        assert!(text.contains(&format!("c{i}")), "服务端账本缺 c{i}");
        assert!(text.contains("base"), "服务端账本缺共同前缀");
    }
}
