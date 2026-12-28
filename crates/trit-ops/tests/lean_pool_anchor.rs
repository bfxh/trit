//! `trit-ops::pool` 顶层控制流的代码级锚点：把 `Pool::new` 的线程数规范化、
//! `Pool::run` 的派发集合、单线程直调与 panic 传播语义与
//! `PoolSpec` / `PoolRefines` 状态机对拍。

use std::panic::{AssertUnwindSafe, catch_unwind};
use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};

use trit_ops::pool::Pool;

#[test]
fn pool_threads_and_dispatch_refine_model() {
    assert_eq!(Pool::new(0).threads(), 1);
    assert_eq!(Pool::new(1).threads(), 1);
    assert_eq!(Pool::new(4).threads(), 4);

    let pool = Pool::new(4);
    let hits = Arc::new((0..4).map(|_| AtomicUsize::new(0)).collect::<Vec<_>>());
    let h = Arc::clone(&hits);
    pool.run(move |k| {
        h[k].fetch_add(1, Ordering::Relaxed);
    });
    assert!(hits.iter().all(|h| h.load(Ordering::Relaxed) == 1));

    let single = Pool::new(1);
    let calls = Arc::new(AtomicUsize::new(0));
    let seen = Arc::new(AtomicUsize::new(usize::MAX));
    let c = Arc::clone(&calls);
    let s = Arc::clone(&seen);
    single.run(move |k| {
        c.fetch_add(1, Ordering::Relaxed);
        s.store(k, Ordering::Relaxed);
    });
    assert_eq!(calls.load(Ordering::Relaxed), 1);
    assert_eq!(seen.load(Ordering::Relaxed), 0);

    let zero = Pool::new(0);
    let zcalls = Arc::new(AtomicUsize::new(0));
    let zseen = Arc::new(AtomicUsize::new(usize::MAX));
    let zc = Arc::clone(&zcalls);
    let zs = Arc::clone(&zseen);
    zero.run(move |k| {
        zc.fetch_add(1, Ordering::Relaxed);
        zs.store(k, Ordering::Relaxed);
    });
    assert_eq!(zcalls.load(Ordering::Relaxed), 1);
    assert_eq!(zseen.load(Ordering::Relaxed), 0);
}

#[test]
fn pool_run_state_machine_refines_model() {
    let pool = Pool::new(4);
    let main = catch_unwind(AssertUnwindSafe(|| {
        pool.run(|k| {
            if k == 0 {
                panic!("main boom");
            }
        });
    }));
    assert!(main.is_err(), "主线程 panic 必须传播");

    // 主线程 panic 后池仍可复用，worker 仍能完整收到 0..4。
    let hits = Arc::new((0..4).map(|_| AtomicUsize::new(0)).collect::<Vec<_>>());
    let h = Arc::clone(&hits);
    pool.run(move |k| {
        h[k].fetch_add(1, Ordering::Relaxed);
    });
    assert!(hits.iter().all(|h| h.load(Ordering::Relaxed) == 1));
}

#[test]
fn pool_panic_priority_matches_model() {
    let pool = Pool::new(4);
    let worker = catch_unwind(AssertUnwindSafe(|| {
        pool.run(|k| {
            if k == 2 {
                panic!("worker boom");
            }
        });
    }));
    assert!(worker.is_err(), "worker panic 必须提升为调用方可见 panic");

    // worker panic 后池状态必须可复用。
    let hits = Arc::new((0..4).map(|_| AtomicUsize::new(0)).collect::<Vec<_>>());
    let h = Arc::clone(&hits);
    pool.run(move |k| {
        h[k].fetch_add(1, Ordering::Relaxed);
    });
    assert!(hits.iter().all(|h| h.load(Ordering::Relaxed) == 1));
}
