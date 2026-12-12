//! 池的共享状态：worker 只拿 `Arc<Shared>`，**不**拿 `Arc<Pool>`。
//!
//! 为什么单独拆出来：如果 worker 持有 `Arc<Pool>`，池自己就永远引用计数不到零——
//! 线程、栈、JoinHandle 一起泄漏，`Drop` 也永远不会跑。共享状态与「池的句柄」分开后，
//! 外部最后一个 `Arc<Pool>` 落地时 `Drop` 能停表、唤醒自旋、逐个 join。

use std::sync::Arc;
use std::sync::Mutex;
use std::sync::atomic::{AtomicBool, AtomicU64, AtomicUsize, Ordering};

pub(crate) type Job = Arc<dyn Fn(usize) + Send + Sync>;

pub(crate) struct Shared {
    pub(crate) epoch: AtomicU64,
    pub(crate) pending: AtomicUsize,
    /// 任一 worker 的作业 panic 时置位；`run` 收尾后据此向调用方传播。
    pub(crate) panicked: AtomicBool,
    /// `Drop` 置位：worker 看到就退出（在自旋等待与每轮作业之间各查一次）。
    pub(crate) stopped: AtomicBool,
    pub(crate) job: Mutex<Option<Job>>,
    /// `run` 不可重入：多个调用方同时派发会互相覆盖 job 槽。
    pub(crate) run_lock: Mutex<()>,
    /// 仅在测试里数：这个池还有几个 worker 活着（线程泄漏用断言抓，不靠等超时）。
    #[cfg(test)]
    pub(crate) alive: AtomicUsize,
}

impl Shared {
    pub(crate) fn new() -> Self {
        Self {
            epoch: AtomicU64::new(0),
            pending: AtomicUsize::new(0),
            panicked: AtomicBool::new(false),
            stopped: AtomicBool::new(false),
            job: Mutex::new(None),
            run_lock: Mutex::new(()),
            #[cfg(test)]
            alive: AtomicUsize::new(0),
        }
    }

    /// 测试面：本池当前活着的 worker 数。
    #[cfg(test)]
    pub(crate) fn alive(&self) -> usize {
        self.alive.load(Ordering::SeqCst)
    }

    /// worker 主体：等 epoch 变化 → 执行 job → 递减 pending；`stopped` 置位就返回。
    pub(crate) fn worker_loop(self: Arc<Self>, k: usize) {
        #[cfg(test)]
        let _alive = AliveGuard::new(&self);
        let mut seen = 0u64;
        loop {
            if self.stopped.load(Ordering::Acquire) {
                return;
            }
            let e = self.epoch.load(Ordering::Acquire);
            if e == seen {
                std::hint::spin_loop();
                continue;
            }
            seen = e;
            let job = self.job.lock().unwrap().clone();
            if let Some(f) = job {
                // worker panic 不能杀死线程、也不能跳过 pending 递减：否则主线程在
                // `run` 里永久自旋，且池永久少一个 worker。catch 住、记标志、照常递减。
                if std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| f(k))).is_err() {
                    self.panicked.store(true, Ordering::Release);
                }
            }
            self.pending.fetch_sub(1, Ordering::Release);
        }
    }
}

#[cfg(test)]
struct AliveGuard(Arc<Shared>);

#[cfg(test)]
impl AliveGuard {
    fn new(shared: &Arc<Shared>) -> Self {
        shared.alive.fetch_add(1, Ordering::SeqCst);
        Self(Arc::clone(shared))
    }
}

#[cfg(test)]
impl Drop for AliveGuard {
    fn drop(&mut self) {
        self.0.alive.fetch_sub(1, Ordering::SeqCst);
    }
}
