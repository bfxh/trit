//! 进程级全局池：`OnceLock` 只建一次，`set_threads` 在首次取池前生效。

use super::Pool;
#[cfg(not(feature = "loom"))]
use super::{Arc, AtomicUsize, Ordering};
#[cfg(not(feature = "loom"))]
use std::sync::OnceLock;

#[cfg(not(feature = "loom"))]
static GLOBAL: OnceLock<Arc<Pool>> = OnceLock::new();
#[cfg(not(feature = "loom"))]
static THREADS: AtomicUsize = AtomicUsize::new(8);

/// 设置全局池线程数（首次取池前生效）。
pub fn set_threads(n: usize) {
    #[cfg(feature = "loom")]
    let _ = n;
    #[cfg(not(feature = "loom"))]
    THREADS.store(n.max(1), Ordering::Relaxed);
}

/// 取全局池。
pub fn global() -> &'static Pool {
    #[cfg(feature = "loom")]
    {
        panic!("loom 模型里不引入全局池：静态单例会把状态带出模型")
    }
    #[cfg(not(feature = "loom"))]
    {
        GLOBAL.get_or_init(|| Pool::new(THREADS.load(Ordering::Relaxed)))
    }
}
