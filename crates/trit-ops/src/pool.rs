//! 自旋线程池。
//!
//! decode 每 token 有上百次小矩阵向量乘，每次派发都唤醒 worker 的话，
//! 调度开销会盖过收益。这里用 epoch + 自旋，单次派发约 1 µs。
//!
//! 实测依据：同机 SmolLM2-135M，rayon 逐 matvec 派发 1 线程 10.54 →
//! 24 线程 7.60 tok/s（负收益）；换成本池后 1 线程 49.75 → 8 线程 79.9。

mod shared;

use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, Mutex, OnceLock};

use shared::Shared;

/// 固定大小的自旋线程池。
///
/// worker 只持有共享状态的 `Arc`，不持有池本身；最后一个 `Arc<Pool>` 落地时
/// [`Drop`] 会停表并 join 每个 worker（否则线程/栈/句柄一起泄漏）。
pub struct Pool {
    n: usize,
    shared: Arc<Shared>,
    handles: Mutex<Vec<std::thread::JoinHandle<()>>>,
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
            let handle = std::thread::spawn(move || worker.worker_loop(k));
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
        if self.n == 1 {
            f(0);
            return;
        }
        // 把「派发 + 收尾」放进内层块：`_serialize` 在此正常 drop，绝不在持锁时 unwind
        //（否则 run_lock 中毒，之后每次 run() 都在 `lock().unwrap()` 处 panic = 池永久失效）。
        let outcome = {
            let _serialize = self.shared.run_lock.lock().unwrap();
            self.shared.panicked.store(false, Ordering::Release);
            *self.shared.job.lock().unwrap() = Some(Arc::new(f));
            self.shared.pending.store(self.n - 1, Ordering::Release);
            self.shared.epoch.fetch_add(1, Ordering::Release);
            let job = self.shared.job.lock().unwrap().clone().unwrap();
            // 主线程 panic 也必须先让 worker 全部结束：否则调用方的缓冲已随 unwind 释放，
            // worker 仍在通过裸指针写它 = use-after-free。先 catch，等齐 pending，清 job，
            // 到块外再 resume（此时已不持 run_lock，不会中毒）。
            let main = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| job(0)));
            while self.shared.pending.load(Ordering::Acquire) != 0 {
                std::hint::spin_loop();
            }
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

static GLOBAL: OnceLock<Arc<Pool>> = OnceLock::new();
static THREADS: AtomicUsize = AtomicUsize::new(8);

/// 设置全局池线程数（首次取池前生效）。
pub fn set_threads(n: usize) {
    THREADS.store(n.max(1), Ordering::Relaxed);
}

/// 取全局池。
pub fn global() -> &'static Pool {
    GLOBAL.get_or_init(|| Pool::new(THREADS.load(Ordering::Relaxed)))
}

/// 裸指针包装：让闭包满足 `Send + Sync`。
///
/// 正确性由 [`Pool::run`] 的完整屏障保证——返回前所有 worker 都已结束。
#[derive(Clone, Copy)]
pub struct Ptr<T>(*mut T);

// SAFETY: 只在 `par_rows_mut` 内使用，每个 worker 只访问自己那一段。
unsafe impl<T> Send for Ptr<T> {}
// SAFETY: 同上；切片被按行切分，无重叠写。
unsafe impl<T> Sync for Ptr<T> {}

impl<T> Ptr<T> {
    /// 包装裸指针。
    #[inline]
    pub fn new(ptr: *mut T) -> Self {
        Ptr(ptr)
    }

    /// 取裸指针。
    #[inline]
    pub fn get(&self) -> *mut T {
        self.0
    }
}

/// 按行分给池里的线程，每个线程拿到自己那一段的裸指针。
///
/// # Safety
/// `ptr` 必须指向至少 `len` 个有效元素；`f` 在不同行之间不得产生重叠写。
pub unsafe fn par_rows_mut<T: 'static, F>(ptr: *mut T, len: usize, f: F)
where
    F: Fn(*mut T, usize) + Send + Sync + 'static,
{
    let pool = global();
    let n = pool.threads();
    if n == 1 || len < 32 {
        for r in 0..len {
            // SAFETY: 由调用方保证。
            unsafe { f(ptr.add(r), r) };
        }
        return;
    }
    let base = Ptr(ptr);
    let chunk = len.div_ceil(n);
    pool.run(move |k| {
        let start = k * chunk;
        let end = ((k + 1) * chunk).min(len);
        for r in start..end {
            // SAFETY: 各 k 的 [start, end) 互不相交。
            unsafe { f(base.get().add(r), r) };
        }
    });
}

#[cfg(test)]
mod lifecycle_tests;
#[cfg(test)]
mod tests;
