//! 自旋线程池。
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
#[cfg(not(feature = "loom"))]
mod thread_key;
mod workers;

pub(crate) use workers::Handle;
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
/// worker 只持有共享状态的 `Arc`，不持有池本身；最后一个 `Arc<Pool>` 落地时 [`Drop`] 会停表并 join 每个 worker，否则线程/栈/句柄一起泄漏。`Drop` 只取 `&mut self` 里的句柄、不碰任何锁，所以不存在「锁中毒了还要 join」那条路。
pub struct Pool {
    n: usize,
    shared: Arc<Shared>,
    handles: Vec<Handle>,
}

impl Pool {
    /// 建池；`n` 个线程（含调用方主线程）。worker 起不来时先收走已起的再 panic（见 `workers::start`）。
    pub fn new(n: usize) -> Arc<Self> {
        let n = n.max(1);
        let shared = Arc::new(Shared::new());
        let handles = workers::start(&shared, n);
        Arc::new(Pool { n, shared, handles })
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
            // 旧作业取出并**在断言前**丢掉：Drop 是用户代码，留到展开里再跑就可能 double panic。
            let leftover = lock(&self.shared.job).take().is_some();
            assert!(!leftover, "池里残留了未清理的作业，拒绝复用");
            *lock(&self.shared.job) = Some(Arc::new(Job::new(f)));
            self.shared.pending.store(self.n - 1, Ordering::Release);
            self.shared.epoch.fetch_add(1, Ordering::Release);
            let job = lock(&self.shared.job).clone().unwrap();
            // 主线程 panic 也要先等齐 worker：否则缓冲随 unwind 释放、worker 仍写裸指针 = UAF；先 catch、等 pending、清 job，块外 resume。
            let main = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
                nested::enter(me, true).call(|| job.call(0))
            }));
            backoff::wait_pending(&self.shared);
            let finished = lock(&self.shared.job).take();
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
        workers::stop(&self.shared, std::mem::take(&mut self.handles));
    }
}
pub use global::{global, set_threads};
#[cfg(all(test, not(feature = "loom")))]
mod lean_pool_internals_anchor_tests;
#[cfg(all(test, not(feature = "loom")))]
mod lifecycle_tests;
#[cfg(all(test, feature = "loom"))]
mod loom_tests;
#[cfg(all(test, not(feature = "loom")))]
#[path = "pool/poison_tests.rs"]
mod poison_tests;
#[cfg(all(test, not(feature = "loom")))]
#[path = "pool/residue_tests.rs"]
mod residue_tests;
#[cfg(all(test, not(feature = "loom")))]
mod tests;
