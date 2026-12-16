//! 两个线程同时内联同一个 n=1 池：旧图按池地址混成一个节点会误判成环，线程 key 后不再误杀。

use std::panic::{AssertUnwindSafe, catch_unwind};
use std::sync::{Arc, Barrier, mpsc};
use std::time::Duration;
use trit_ops::pool::Pool;

fn with_watchdog<F: FnOnce() -> bool + Send + 'static>(f: F) -> bool {
    let (tx, rx) = mpsc::channel();
    std::thread::spawn(move || {
        let _ = tx.send(f());
    });
    rx.recv_timeout(Duration::from_secs(15)).unwrap_or(false)
}

#[test]
fn two_threads_inline_same_single_pool_is_not_a_cycle() {
    assert!(with_watchdog(|| {
        let a = Pool::new(1);
        let q = Pool::new(2);
        let gate = Arc::new(Barrier::new(2));
        let (a1, q1, g1) = (Arc::clone(&a), Arc::clone(&q), Arc::clone(&gate));
        let holder = std::thread::spawn(move || {
            q1.run(move |k| {
                if k == 1 {
                    let g = Arc::clone(&g1);
                    a1.run(move |_| {
                        g.wait();
                    });
                }
            });
        });
        std::thread::sleep(Duration::from_millis(100)); // worker 已进到 a 的内联里
        let (a2, q2) = (Arc::clone(&a), Arc::clone(&q));
        let waiter = std::thread::spawn(move || {
            catch_unwind(AssertUnwindSafe(move || {
                a2.run(move |_| q2.run(|_| {}));
            }))
            .is_ok()
        });
        std::thread::sleep(Duration::from_millis(100)); // waiter 已阻塞在 q 的 run_lock 上
        let release = std::thread::spawn(move || gate.wait());
        let ok = waiter.join().unwrap();
        holder.join().unwrap();
        release.join().unwrap();
        ok
    }));
}
