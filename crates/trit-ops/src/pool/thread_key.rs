//! 线程 key：给单线程池的内联执行当图节点后缀，区分不同线程上的同一个池。

use std::cell::Cell;
use std::sync::atomic::{AtomicU64, Ordering};

static NEXT: AtomicU64 = AtomicU64::new(1);

thread_local! {
    static KEY: Cell<u64> = const { Cell::new(0) };
}

/// 当前线程的 key；首次调用时分配，进程内唯一。
pub(super) fn key() -> u64 {
    KEY.with(|c| {
        if c.get() == 0 {
            c.set(NEXT.fetch_add(1, Ordering::SeqCst));
        }
        c.get()
    })
}
