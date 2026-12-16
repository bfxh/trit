//! 单线程池没有 run_lock，但跨池成环仍可能经由它回到有锁的池。

use std::panic::{AssertUnwindSafe, catch_unwind};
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
fn cycle_through_single_thread_pool_panics_instead_of_deadlocking() {
    assert!(with_watchdog(|| {
        let a = Pool::new(2);
        let b = Pool::new(1);
        let (a_in, a_back) = (std::sync::Arc::clone(&a), std::sync::Arc::clone(&a));
        let caught = catch_unwind(AssertUnwindSafe(move || {
            a_in.run(move |k| {
                if k == 0 {
                    let a_back = std::sync::Arc::clone(&a_back);
                    b.run(move |_| a_back.run(|_| {}));
                }
            });
        }));
        caught.is_err()
    }));
}

#[test]
fn cycle_through_single_thread_chain_panics_instead_of_deadlocking() {
    assert!(with_watchdog(|| {
        let a = Pool::new(2);
        let b = Pool::new(1);
        let c = Pool::new(1);
        let (a_in, a_back) = (std::sync::Arc::clone(&a), std::sync::Arc::clone(&a));
        let caught = catch_unwind(AssertUnwindSafe(move || {
            a_in.run(move |k| {
                if k == 0 {
                    let a_back = std::sync::Arc::clone(&a_back);
                    let c = std::sync::Arc::clone(&c);
                    b.run(move |_| {
                        let a_back = std::sync::Arc::clone(&a_back);
                        c.run(move |_| a_back.run(|_| {}));
                    });
                }
            });
        }));
        caught.is_err()
    }));
}

#[test]
fn mutual_recursion_through_single_thread_pools_is_allowed() {
    assert!(with_watchdog(|| {
        let a = Pool::new(1);
        let b = Pool::new(1);
        let (a_in, a_back) = (std::sync::Arc::clone(&a), std::sync::Arc::clone(&a));
        let b_in = std::sync::Arc::clone(&b);
        a_in.run(move |_| {
            let a_back = std::sync::Arc::clone(&a_back);
            b_in.run(move |_| {
                a_back.run(|_| {});
            });
        });
        true
    }));
}
