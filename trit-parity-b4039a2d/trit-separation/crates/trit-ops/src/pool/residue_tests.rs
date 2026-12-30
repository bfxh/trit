//! 残留作业的收尾顺序：拒绝复用之前必须先把旧作业丢掉。
//!
//! 旧作业里装的是用户闭包，Drop 就是用户代码。若它一路活到 `assert!` 展开时才被丢，
//! Drop 里再 panic 一次就是 double panic——进程 abort，而不是一次可捕获的失败。

use super::job::Job;
use super::lock::lock;
use super::{Arc, Pool};
use std::panic::{AssertUnwindSafe, catch_unwind};
use std::sync::atomic::{AtomicBool, Ordering};

/// 记录"我是不是在展开里被丢的"：`thread::panicking()` 为真即 Drop 跑在 unwind 上。
struct Probe(Arc<AtomicBool>);

impl Drop for Probe {
    fn drop(&mut self) {
        self.0.store(std::thread::panicking(), Ordering::SeqCst);
    }
}

#[test]
fn leftover_job_is_dropped_before_the_panic() {
    let pool = Pool::new(2);
    let unwound = Arc::new(AtomicBool::new(true));
    let probe = Probe(Arc::clone(&unwound));
    *lock(&pool.shared.job) = Some(Arc::new(Job::new(move |_| {
        let _ = &probe; // 只是把 Probe 带进作业：作业被丢时一起丢
    })));

    let first = catch_unwind(AssertUnwindSafe(|| pool.run(|_| {})));
    assert!(first.is_err(), "残留作业必须拒绝这一次复用");
    assert!(
        !unwound.load(Ordering::SeqCst),
        "残留作业的 Drop 跑在展开里（Drop 再 panic 一次就是 abort）"
    );
    assert!(
        catch_unwind(AssertUnwindSafe(|| pool.run(|_| {}))).is_ok(),
        "拒绝一次之后池要还能用"
    );
}
