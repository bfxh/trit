#![cfg(feature = "full")]
//! 锁中毒自愈：某个 handler 在持锁时 panic（被 `guard::run_guarded` 吞掉）会让 journal 的
//! `RwLock` 永久中毒；此后 `.expect("锁中毒")` 在每个请求上都 panic，服务端变成静默 DoS。
//! 本文件钉住：中毒之后的下一个请求必须照常应答。

use std::net::SocketAddr;
use std::sync::{Arc, RwLock};
use trit_immune::*;

fn temp(name: &str) -> std::path::PathBuf {
    std::env::temp_dir().join(format!("trit-immune-{name}-{}.journal", std::process::id()))
}

/// 在写锁内 panic，制造真正的 `RwLock` 中毒（返回毒化后的共享 journal）。
fn poisoned_journal(name: &str) -> Arc<RwLock<Journal>> {
    let pa = temp(name);
    let _ = std::fs::remove_file(&pa);
    let mut j = Journal::create_as(&pa, "main", 0).unwrap();
    let cfg = j.spawn(NodeId(0), NodeKind::Delta, "配置").unwrap();
    j.record(cfg, Trit::Hardened, None, "通过").unwrap();
    let shared = Arc::new(RwLock::new(j));
    let p = Arc::clone(&shared);
    let boom = std::panic::catch_unwind(std::panic::AssertUnwindSafe(move || {
        let _g = p.write().unwrap();
        panic!("持锁 panic：毒化 journal");
    }));
    assert!(boom.is_err());
    assert!(shared.read().is_err(), "前提：锁应已经中毒");
    shared
}

fn serve(shared: Arc<RwLock<Journal>>, psk: bool) -> SocketAddr {
    let srv = Server::from_shared(shared);
    let srv = if psk { srv.with_psk([b'k'; 32]) } else { srv };
    srv.serve("127.0.0.1:0".parse().unwrap()).expect("起服务器")
}

#[test]
fn poisoned_journal_is_healed_before_next_request() {
    let addr = serve(poisoned_journal("poison-heal"), false);
    let (s, b) = server::client::get(addr, "/v1/render").unwrap();
    assert_eq!(s, 200, "中毒后首个请求应 200：{b}");
    // 连续多打几次：解毒一次后必须持续可用，而不是“一次侥幸”
    for _ in 0..3 {
        assert_eq!(
            server::client::get(addr, "/v1/suspects").unwrap().0,
            200,
            "中毒后读端点应持续可用"
        );
    }
}

#[test]
fn poisoned_journal_still_serves_writes() {
    let addr = serve(poisoned_journal("poison-heal-write"), true);
    let (s, b) = server::client::post_auth(
        addr,
        "/v1/scan",
        b"kkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkk",
        "SNIP\t1\tel.innerHTML = userInput;",
    )
    .unwrap_or_else(|e| panic!("写端点不应在中毒后断连：{e}"));
    assert_eq!(s, 200, "中毒后写端点应照常入账：{b}");
}
