//! 自旋线程池。
//!
//! 每次派发都唤醒 worker 的调度开销会盖过收益；这里用 epoch + 自旋，单次约 1 µs。
//! 实测：同机 SmolLM2-135M，rayon 逐 matvec 1 线程 10.54 → 24 线程 7.60 tok/s（负收益）；换本池 49.75 → 79.9。
mod backoff;
#[cfg(not(feature = "loom"))]
mod deadlock;
mod global;
mod job;
mod nested;
mod rows;
mod shared;

use {job::Job, shared::Shared};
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

#[cfg(feature = "loom")]
pub(crate) type Handle = loom::thread::JoinHandle<()>;
#[cfg(not(feature = "loom"))]
pub(crate) type Handle = std::thread::JoinHandle<()>;

#[cfg(feature = "loom")]
pub(crate) fn spawn<F: FnOnce() + Send + 'static>(f: F) -> Handle {
    loom::thread::spawn(f)
}
#[cfg(not(feature = "loom"))]
pub(crate) fn spawn<F: FnOnce() + Send + 'static>(f: F) -> Handle {
    std::thread::spawn(f)
}

/// 固定大小的自旋线程池。
///
/// worker 只持有共享状态的 `Arc`，不持有池本身；最后一个 `Arc<Pool>` 落地时
/// [`Drop`] 会停表并 join 每个 worker（否则线程/栈/句柄一起泄漏）。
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
            pool.handles.lock().unwrap().push(handle);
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
        if self.n == 1 {
            let _inside = nested::enter(me);
            f(0);
            return;
        }
        // 跨池成环：在作业里发起 run 时先登记等待边，成环就在拿锁前 panic；单线程池没有 run_lock，不进图。
        #[cfg(not(feature = "loom"))]
        let _edge = deadlock::enter(me);
        // 派发+收尾放在内层块：`_serialize` 正常 drop，绝不在持锁时 unwind（防 run_lock 中毒）。
        let outcome = {
            let _serialize = self.shared.run_lock.lock().unwrap();
            self.shared.panicked.store(false, Ordering::Release);
            *self.shared.job.lock().unwrap() = Some(Arc::new(Job::new(f)));
            self.shared.pending.store(self.n - 1, Ordering::Release);
            self.shared.epoch.fetch_add(1, Ordering::Release);
            let job = self.shared.job.lock().unwrap().clone().unwrap();
            // 主线程 panic 也要先等齐 worker：否则缓冲随 unwind 释放、worker 仍写裸指针 = UAF；先 catch、等 pending、清 job，块外 resume。
            let main = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
                nested::enter(me).call(|| job.call(0))
            }));
            backoff::wait_pending(&self.shared);
            *self.shared.job.lock().unwrap() = None;
            (main, self.shared.panicked.load(Ordering::Acquire))
        };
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
        // 先置停表再 bump epoch：自旋等待中的 worker 看到 stopped 直接返回，
        // 正在执行作业的 worker 跑完这一轮后也会看到 stopped。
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
mod tests;
