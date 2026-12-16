//! 自旋退避：连续空转超过上限就让出时间片，而不是一直占着核。
//!
//! 派发间隔只有几微秒时纯自旋划算（约 1 µs/次），但线程数接近逻辑核数时会与干活
//! 线程抢核：实测 24 线程 131072×1024 掉到 15 GMAC/s，8 线程 111、16 线程 183。
//! 4096 次自旋约 2 µs，连续派发仍全程自旋。

use super::{Ordering, Shared};

/// 纯自旋次数上限；超过后让出时间片。
const BACKOFF_SPINS: u32 = 1 << 12;

/// 空转一步：先自旋，超过上限后让出时间片。
#[inline]
pub(crate) fn step(spins: &mut u32) {
    if *spins < BACKOFF_SPINS {
        *spins = spins.saturating_add(1);
        spin_once();
    } else {
        std::thread::yield_now();
    }
}

/// 等 worker 全部结束（`pending` 归零），带退避。
pub(crate) fn wait_pending(shared: &Shared) {
    let mut spins = 0u32;
    while shared.pending.load(Ordering::Acquire) != 0 {
        step(&mut spins);
    }
}

#[inline]
fn spin_once() {
    #[cfg(feature = "loom")]
    loom::hint::spin_loop();
    #[cfg(not(feature = "loom"))]
    std::hint::spin_loop();
}
