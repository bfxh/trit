//! 状态锁的取用：中毒即取回内部值，绝不把一次持锁 panic 升级成后续请求全红。
//!
//! 为什么要有这层：`guard::run_guarded` 会吞掉 handler 的 panic，持锁 panic 留下的
//! 中毒标志却会一直挂着；路由表里每个 `.expect("锁中毒")` 都会在**后续每个请求**上
//! 再 panic 一次——服务端还能 accept、却永不回包。取锁统一走 `rd`/`wr`，毒化只影响
//! 那一次请求的收尾，不影响整个服务。
//!
//! `server/http.rs::handle` 的入口解毒是第二道防线：它把毒化清掉，之后 `rd`/`wr`
//! 甚至连 `PoisonError` 都碰不到。两层都留着，是因为「一次 panic」在这里只允许
//! 让一个连接失败，不允许让进程级能力降级。

use std::sync::{PoisonError, RwLock, RwLockReadGuard, RwLockWriteGuard};

/// 读锁：中毒（某次持锁 panic）也照样取回内部值继续用。
pub(crate) fn rd<T>(m: &RwLock<T>) -> RwLockReadGuard<'_, T> {
    m.read().unwrap_or_else(PoisonError::into_inner)
}

/// 写锁：同上。取回的是 panic 那一刻的半成品状态，调用方按「越权写者已死」处理。
pub(crate) fn wr<T>(m: &RwLock<T>) -> RwLockWriteGuard<'_, T> {
    m.write().unwrap_or_else(PoisonError::into_inner)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::Arc;

    /// 造真的中毒：写锁内 panic，毒化标志留在同一把锁上。
    fn poisoned() -> Arc<RwLock<u8>> {
        let m = Arc::new(RwLock::new(7));
        let c = Arc::clone(&m);
        let boom = std::panic::catch_unwind(std::panic::AssertUnwindSafe(move || {
            let _g = c.write().unwrap();
            panic!("持锁 panic：毒化");
        }));
        assert!(boom.is_err());
        assert!(m.read().is_err(), "前提：锁应已中毒");
        m
    }

    #[test]
    fn poisoned_read_is_still_served() {
        let m = poisoned();
        assert_eq!(*rd(&m), 7, "中毒后读锁仍应取回内部值");
    }

    #[test]
    fn poisoned_write_is_still_served() {
        let m = poisoned();
        *wr(&m) = 9;
        assert_eq!(*rd(&m), 9, "中毒后写锁仍应可写，且写入可见");
    }
}
