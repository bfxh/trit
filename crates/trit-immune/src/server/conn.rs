//! 连接监听循环 + 资源上限（审计 M1）：每连接设读写超时、并发数设上限，
//! 防 slowloris（半开连接永久占线程）与连接耗尽（每连接一线程却不设上限）。

use std::sync::atomic::{AtomicUsize, Ordering};
use std::time::Duration;

mod guard;
mod listen;

pub(crate) use listen::serve;

/// 单连接读写超时：半开连接（只发半个头）到点即被关，不再永久占一个线程。
const REQUEST_WAIT: Duration = Duration::from_secs(15);
/// 并发连接上限：超出的连接立即关闭，线程数有界。
const MAX_CONN: usize = 256;

fn admit(live: &AtomicUsize, max: usize) -> bool {
    if live.fetch_add(1, Ordering::SeqCst) >= max {
        live.fetch_sub(1, Ordering::SeqCst);
        false
    } else {
        true
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn admit_caps_concurrent_connections() {
        let live = AtomicUsize::new(0);
        assert!(admit(&live, 2));
        assert!(admit(&live, 2));
        assert!(!admit(&live, 2), "第三个连接应被拒（到并发上限）");
        assert_eq!(live.load(Ordering::SeqCst), 2, "被拒的要回滚计数");
        // 释放一个后可再收一个
        live.fetch_sub(1, Ordering::SeqCst);
        assert!(admit(&live, 2));
    }
}
