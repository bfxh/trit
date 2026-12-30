//! 安全网自己触发之后，池必须还能用：自锁/成环的 panic 不能把 `run_lock` 或作业槽留在脏状态。
//!
//! 这两条是「拦住挂死」的最后一层，如果拦完池就废了，等于把挂死换成了永久不可用。

use std::panic::{AssertUnwindSafe, catch_unwind};
use std::sync::Arc;
use std::sync::mpsc;
use std::time::Duration;
use trit_ops::pool::Pool;

/// 真挂死时这个用例不会返回；看门狗把它变成 15 秒后的失败，而不是挂住 CI。
fn with_watchdog<F: FnOnce() -> bool + Send + 'static>(f: F) -> bool {
    let (tx, rx) = mpsc::channel();
    std::thread::spawn(move || {
        let _ = tx.send(f());
    });
    rx.recv_timeout(Duration::from_secs(15)).unwrap_or(false)
}

#[test]
fn pool_survives_its_own_nested_panic() {
    assert!(with_watchdog(|| {
        let pool = Pool::new(2);
        let (outer, inner) = (Arc::clone(&pool), Arc::clone(&pool));
        let caught = catch_unwind(AssertUnwindSafe(move || {
            outer.run(move |_| inner.run(|_| {}));
        }));
        // 拦下只是第一步：`run_lock` 必须已经放掉、作业槽必须已经清空，否则下一次 `run`
        // 会撞上「池里残留了未清理的作业」或永久等锁。
        caught.is_err()
            && catch_unwind(AssertUnwindSafe(|| {
                pool.run(|k| {
                    std::hint::black_box(k);
                });
            }))
            .is_ok()
    }));
}

#[test]
fn pools_survive_their_own_cycle_panic() {
    assert!(with_watchdog(|| {
        let a = Pool::new(2);
        let b = Pool::new(2);
        let (a_in, a_back, b_in) = (Arc::clone(&a), Arc::clone(&a), Arc::clone(&b));
        let caught = catch_unwind(AssertUnwindSafe(move || {
            a_in.run(move |_| {
                let (b_in, a_back) = (Arc::clone(&b_in), Arc::clone(&a_back));
                b_in.run(move |_| a_back.run(|_| {}));
            });
        }));
        // 判环是在 `run_lock` 阻塞前 panic 的，两个池的锁都要回到可用状态。
        caught.is_err()
            && catch_unwind(AssertUnwindSafe(|| {
                a.run(|k| {
                    std::hint::black_box(k);
                });
                b.run(|k| {
                    std::hint::black_box(k);
                });
            }))
            .is_ok()
    }));
}
