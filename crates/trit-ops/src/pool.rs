//! 自旋线程池。
//!
//! 每次派发都唤醒 worker 的调度开销会盖过收益；这里用 epoch + 自旋，单次约 1 µs。实测同机 SmolLM2-135M，rayon 逐 matvec 1 线程 10.54 → 24 线程 7.60 tok/s（负收益）；换本池 49.75 → 79.9。
mod backoff;
#[cfg(not(feature = "loom"))]
mod deadlock;
mod global;
mod job;
mod lock;
mod nested;
mod rows;
mod run_lock;
mod shared;
mod spawn;
#[cfg(not(feature = "loom"))]
mod thread_key;

pub(crate) use spawn::{Handle, spawn};
use {job::Job, lock::lock, shared::Shared};
// std / loom 的唯一开关：`--features loom` 时同步原语与线程换 loom 版（建模用）。
#[cfg(feature = "loom")]
pub(crate) use loom::sync::atomic::{AtomicBool, AtomicU64, AtomicUsize, Ordering};
#[cfg(feature = "loom")]
pub(crate) use loom::sync::{Arc, Mutex};
#[cfg(not(feature = "loom"))]
pub(crate) use std::sync::atomic::{AtomicBool, AtomicU64, AtomicUsize, Ordering};
#[cfg(not(feature = "loom"))]
pub(crate) use std::sync::{Arc, Mutex};

pub(crate) use rows::Ptr;
pub use rows::par_rows_mut;

/// 固定大小的自旋线程池。
///
/// worker 只持有共享状态的 `Arc`，不持有池本身；最后一个 `Arc<Pool>` 落地时 [`Drop`] 会停表并 join 每个 worker，否则线程/栈/句柄一起泄漏。
pub struct Pool {
    n: usize,
    shared: Arc<Shared>,
    handles: Mutex<Vec<Handle>>,
}

impl Pool {
    /// 建池；`n` 个线程（含调用方主线程）。
    pub fn new(n: usize) -> Arc<Self> {
        let n = n.max(1);
        let shared = Arc::new(Shared::new());
        let pool = Arc::new(Pool {
            n,
            shared: Arc::clone(&shared),
            handles: Mutex::new(Vec::new()),
        });
        for k in 1..n {
            let worker = Arc::clone(&shared);
            let handle = spawn(move || Shared::worker_loop(worker, k));
            lock(&pool.handles).push(handle);
        }
        pool
    }

    /// 线程数。
    #[inline]
    pub fn threads(&self) -> usize {
        self.n
    }

    /// 把 `0..n` 分给各线程并等待全部完成。
    pub fn run<F>(&self, f: F)
    where
        F: Fn(usize) + Send + Sync + 'static,
    {
        let me = self.shared.as_ref() as *const Shared as *const ();
        nested::assert_not_nested(me);
        #[cfg(not(feature = "loom"))]
        let _edge = deadlock::enter(me, self.n > 1);
        if self.n == 1 {
            let _inside = nested::enter(me, false);
            f(0);
            return;
        }
        let outcome = {
            let _serialize = run_lock::acquire(&self.shared, me, self.n > 1);
            self.shared.panicked.store(false, Ordering::Release);
            // 上次持锁 panic 可能留下旧作业：先取出来，锁外再丢（Drop 是用户代码）。
            let mut finished = lock(&self.shared.job).take();
            assert!(finished.is_none(), "池里残留了未清理的作业，拒绝复用");
            *lock(&self.shared.job) = Some(Arc::new(Job::new(f)));
            self.shared.pending.store(self.n - 1, Ordering::Release);
            self.shared.epoch.fetch_add(1, Ordering::Release);
            let job = lock(&self.shared.job).clone().unwrap();
            // 主线程 panic 也要先等齐 worker：否则缓冲随 unwind 释放、worker 仍写裸指针 = UAF；先 catch、等 pending、清 job，块外 resume。
            let main = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
                nested::enter(me, true).call(|| job.call(0))
            }));
            backoff::wait_pending(&self.shared);
            finished = lock(&self.shared.job).take();
            (main, self.shared.panicked.load(Ordering::Acquire), finished)
        };
        // 闭包捕获值的 Drop 可能在两把锁释放前 panic 并毒化 run_lock：先 take 出来，锁外再丢。
        drop(outcome.2);
        if let Err(payload) = outcome.0 {
            std::panic::resume_unwind(payload);
        }
        if outcome.1 {
            panic!("线程池任务 panic（worker 已捕获，池状态已一致，可继续使用）");
        }
    }
}
impl Drop for Pool {
    fn drop(&mut self) {
        // 先置停表再 bump epoch：自旋等待中的 worker 看到 stopped 直接返回，正在跑的跑完这轮也会看到。
        self.shared.stopped.store(true, Ordering::Release);
        self.shared.epoch.fetch_add(1, Ordering::Release);
        let handles = match self.handles.lock() {
            Ok(mut handles) => handles.drain(..).collect::<Vec<_>>(),
            Err(poisoned) => poisoned.into_inner().drain(..).collect(),
        };
        for handle in handles {
            let _ = handle.join();
        }
    }
}

pub use global::{global, set_threads};

#[cfg(all(test, not(feature = "loom")))]
mod lifecycle_tests;
#[cfg(all(test, feature = "loom"))]
mod loom_tests;
#[cfg(all(test, not(feature = "loom")))]
#[path = "pool/poison_tests.rs"]
mod poison_tests;
#[cfg(all(test, not(feature = "loom")))]
mod tests;
