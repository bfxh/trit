//! 锁空着的时候不成死锁：`A(1) → B(2) → A(1)` 末端返回是合法形状（曾按图误杀）。

use std::panic::{AssertUnwindSafe, catch_unwind};
use std::sync::Arc;
use std::sync::mpsc;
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
fn single_thread_outer_two_thread_inner_is_allowed() {
    assert!(with_watchdog(|| {
        let a = Pool::new(1);
        let b = Pool::new(2);
        let (b_in, a_back) = (Arc::clone(&b), Arc::clone(&a));
        let caught = catch_unwind(AssertUnwindSafe(move || {
            a.run(move |_| {
                let back = Arc::clone(&a_back);
                b_in.run(move |_| back.run(|_| {}));
            });
        }));
        caught.is_ok()
    }));
}
