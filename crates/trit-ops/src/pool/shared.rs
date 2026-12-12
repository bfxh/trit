//! 池的共享状态：worker 只拿 `Arc<Shared>`，**不**拿 `Arc<Pool>`。否则池自己永远
//! 引用计数不到零：线程、栈、JoinHandle 一起泄漏，`Drop` 也永远不跑。

use super::job::Job;
use super::{Arc, AtomicBool, AtomicU64, AtomicUsize, Mutex, Ordering};

pub(crate) struct Shared {
    pub(crate) epoch: AtomicU64,
    pub(crate) pending: AtomicUsize,
    /// 任一 worker 的作业 panic 时置位；`run` 收尾后据此向调用方传播。
    pub(crate) panicked: AtomicBool,
    /// `Drop` 置位：worker 看到就退出（在自旋等待与每轮作业之间各查一次）。
    pub(crate) stopped: AtomicBool,
    pub(crate) job: Mutex<Option<Arc<Job>>>,
    /// `run` 不可重入：多个调用方同时派发会互相覆盖 job 槽。
    pub(crate) run_lock: Mutex<()>,
    /// 仅在测试里数：这个池还有几个 worker 活着（线程泄漏用断言抓，不靠等超时）。
    #[cfg(all(test, not(feature = "loom")))]
    pub(crate) alive: AtomicUsize,
}

#[inline]
pub(crate) fn spin() {
    #[cfg(feature = "loom")]
    loom::hint::spin_loop();
    #[cfg(not(feature = "loom"))]
    std::hint::spin_loop();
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
            #[cfg(all(test, not(feature = "loom")))]
            alive: AtomicUsize::new(0),
        }
    }

    #[cfg(all(test, not(feature = "loom")))]
    pub(crate) fn alive(&self) -> usize {
        self.alive.load(Ordering::SeqCst)
    }

    /// worker 主体：等 epoch 变化 → 执行 job → 递减 pending；`stopped` 置位就返回。
    pub(crate) fn worker_loop(shared: Arc<Self>, k: usize) {
        #[cfg(all(test, not(feature = "loom")))]
        let _alive = AliveGuard::new(&shared);
        let mut seen = 0u64;
        loop {
            if shared.stopped.load(Ordering::Acquire) {
                return;
            }
            let e = shared.epoch.load(Ordering::Acquire);
            if e == seen {
                spin();
                continue;
            }
            seen = e;
            let job = shared.job.lock().unwrap().clone();
            if let Some(f) = job {
                // worker panic 不能杀死线程、也不能跳过 pending 递减：否则主线程在
                // `run` 里永久自旋，且池永久少一个 worker。catch 住、记标志、照常递减。
                if std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| f.call(k))).is_err() {
                    shared.panicked.store(true, Ordering::Release);
                }
            }
            shared.pending.fetch_sub(1, Ordering::Release);
        }
    }
}
#[cfg(all(test, not(feature = "loom")))]
struct AliveGuard(Arc<Shared>);
#[cfg(all(test, not(feature = "loom")))]
impl AliveGuard {
    fn new(shared: &Arc<Shared>) -> Self {
        shared.alive.fetch_add(1, Ordering::SeqCst);
        Self(Arc::clone(shared))
    }
}
#[cfg(all(test, not(feature = "loom")))]
impl Drop for AliveGuard {
    fn drop(&mut self) {
        self.0.alive.fetch_sub(1, Ordering::SeqCst);
    }
}
