//! 取 `run_lock`：真空着直接拿；被占着才查环再阻塞——嵌套 `run` 只在真要等锁时判死锁。
//! 锁空着就没人等，`A(1) → B(2) → A(1)` 这种末端返回的合法形状不该被误杀。

use super::lock::{self, Guard};
use super::shared::Shared;

/// 拿 `run_lock`；`child` 是本池地址，供环检查从 `child` 回溯到当前作业所属的池。
#[cfg(not(feature = "loom"))]
pub(super) fn acquire<'a>(shared: &'a Shared, child: *const (), locked: bool) -> Guard<'a, ()> {
    match shared.run_lock.try_lock() {
        Ok(guard) => guard,
        Err(err) => {
            if let std::sync::TryLockError::WouldBlock = &err {
                super::deadlock::assert_acyclic(child as usize, locked);
            }
            drop(err);
            lock::lock(&shared.run_lock)
        }
    }
}

#[cfg(feature = "loom")]
pub(super) fn acquire<'a>(shared: &'a Shared, _child: *const (), _locked: bool) -> Guard<'a, ()> {
    lock::lock(&shared.run_lock)
}
