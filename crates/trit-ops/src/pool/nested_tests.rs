use super::super::{Arc, Pool};
use std::panic::{AssertUnwindSafe, catch_unwind};
use std::sync::mpsc;
use std::time::Duration;

/// 真自锁时这个用例会永远不返回；看门狗把它变成 15 秒后的失败，而不是挂住 CI。
fn with_watchdog<F: FnOnce() -> bool + Send + 'static>(f: F) -> bool {
    let (tx, rx) = mpsc::channel();
    std::thread::spawn(move || {
        let _ = tx.send(f());
    });
    rx.recv_timeout(Duration::from_secs(15)).unwrap_or(false)
}

#[test]
fn nested_run_on_same_pool_panics_instead_of_deadlocking() {
    assert!(with_watchdog(|| {
        let pool = Pool::new(2);
        let inner = Arc::clone(&pool);
        let outer = Arc::clone(&pool);
        let caught = catch_unwind(AssertUnwindSafe(move || {
            outer.run(move |_| {
                inner.run(|_| {});
            });
        }));
        caught.is_err()
    }));
}

#[test]
fn nested_run_on_another_pool_is_allowed() {
    assert!(with_watchdog(|| {
        let outer = Pool::new(2);
        let inner = Pool::new(2);
        outer.run(move |_| {
            inner.run(|k| {
                std::hint::black_box(k);
            });
        });
        true
    }));
}
