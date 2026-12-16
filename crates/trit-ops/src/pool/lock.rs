//! 取锁的唯一入口：中毒后取回值继续用，而不是让池 fail-fast。
//!
//! `Mutex` 的中毒只是"上次持锁时 panic 过"的信号，不代表被保护的值坏了：
//! 这里两把锁保护的分别是作业槽（一次赋值/清空）与纯互斥（不承载数据）。
//! 持锁 panic 之后值仍完整，恢复比让池永久不可用更安全。

#[cfg(feature = "loom")]
pub(crate) type Guard<'a, T> = loom::sync::MutexGuard<'a, T>;
#[cfg(not(feature = "loom"))]
pub(crate) type Guard<'a, T> = std::sync::MutexGuard<'a, T>;

/// 取锁；中毒时取回内部值（guard 已由 panic 释放，锁本身没有被占用）。
pub(crate) fn lock<T>(m: &super::Mutex<T>) -> Guard<'_, T> {
    m.lock().unwrap_or_else(|e| e.into_inner())
}
