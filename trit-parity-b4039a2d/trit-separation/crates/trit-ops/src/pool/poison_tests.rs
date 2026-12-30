//! 锁中毒后的恢复：一次持锁 panic 不能把池变成永久不可用。

use super::{Mutex, Pool};
use std::panic::{AssertUnwindSafe, catch_unwind};

/// 在持锁时 panic，把锁毒化；随后断言锁确实中毒（否则用例失去意义）。
fn poison<T>(m: &Mutex<T>) {
    let caught = catch_unwind(AssertUnwindSafe(|| {
        let _guard = m.lock().unwrap();
        panic!("poison");
    }));
    assert!(caught.is_err(), "构造中毒失败");
    assert!(m.lock().is_err(), "锁没有被毒化，用例已失效");
}

#[test]
fn poisoned_run_lock_still_allows_run() {
    let pool = Pool::new(2);
    poison(&pool.shared.run_lock);
    pool.run(|k| {
        std::hint::black_box(k);
    });
}

#[test]
fn poisoned_job_slot_still_allows_run() {
    let pool = Pool::new(2);
    poison(&pool.shared.job);
    pool.run(|k| {
        std::hint::black_box(k);
    });
}
