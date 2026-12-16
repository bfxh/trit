//! 并发位归还：handler panic 也必须把 `live` 减回去。
//!
//! 原先 `live.fetch_sub` 写在 `handler(stream)` 之后；handler 一旦 panic、线程展开退出，
//! 这一行永远不执行，占位只增不减——256 次 panic 后监听循环永久拒绝所有新连接。

use std::sync::atomic::{AtomicUsize, Ordering};

/// 调用方已在 `admit` 里占过位；这里保证无论 `f` 正常返回还是 panic 都只减一次。
pub(super) fn run_guarded<H: FnOnce()>(live: &AtomicUsize, f: H) {
    let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(f));
    live.fetch_sub(1, Ordering::SeqCst);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn panic_still_releases_slot() {
        let live = AtomicUsize::new(1);
        run_guarded(&live, || panic!("handler boom"));
        assert_eq!(live.load(Ordering::SeqCst), 0, "panic 后并发位没归还");
    }
}
