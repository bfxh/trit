//! 堆上的账：反复建/跑/丢线程池，进程存活的字节数必须回到基线。
//!
//! 线程泄漏用「进程里还剩几个 worker」查（`lifecycle_tests` + Miri 的线程残留检查），
//! 但 worker 手里的 `Arc<Shared>`、派发用的作业盒、`JoinHandle` 背后的控制块都在堆上：
//! 只要有一个 `Arc` 没落地，这些字节就跟着线程一起活着。这里直接对分配器记账，
//! 让「泄漏」变成一条可复现的数值断言，而不是靠人看 RSS。
//!
//! 三条路径分开量：整池重建（Drop 有没有把 Arc 还清）、同池复用（每轮的作业盒有没有
//! 释放）、panic 收尾（展开路径上有没有跳过销账）。

use std::alloc::{GlobalAlloc, Layout, System};
use std::hint::black_box;
use std::sync::atomic::{AtomicIsize, Ordering};

use trit_ops::pool::Pool;

static LIVE: AtomicIsize = AtomicIsize::new(0);

struct Counting;

// SAFETY: 仅仅在系统分配器外面套一层记账，指针原样返回/原样释放；
// 计的是 `Layout::size`，不碰内存内容，也不改变对齐与所有权。
unsafe impl GlobalAlloc for Counting {
    // SAFETY: 调用方按 `GlobalAlloc` 契约传入合法 `layout`；失败返回空指针不记账。
    unsafe fn alloc(&self, layout: Layout) -> *mut u8 {
        // SAFETY: 同上，转交给系统分配器。
        let p = unsafe { System.alloc(layout) };
        if !p.is_null() {
            LIVE.fetch_add(layout.size() as isize, Ordering::Relaxed);
        }
        p
    }

    // SAFETY: `ptr` 必须来自本分配器且 `layout` 与分配时一致（`GlobalAlloc` 契约）。
    unsafe fn dealloc(&self, ptr: *mut u8, layout: Layout) {
        LIVE.fetch_sub(layout.size() as isize, Ordering::Relaxed);
        // SAFETY: 同上，转交给系统分配器。
        unsafe { System.dealloc(ptr, layout) };
    }
}

#[global_allocator]
static A: Counting = Counting;

fn live() -> isize {
    LIVE.load(Ordering::Relaxed)
}

/// 预热 4 轮再取基线：让测试框架、线程名、TLS 这些一次性分配先发生。
fn measure(rounds: usize, mut step: impl FnMut()) -> isize {
    for _ in 0..4 {
        step();
    }
    std::thread::yield_now();
    let base = live();
    for _ in 0..rounds {
        step();
    }
    std::thread::yield_now();
    live() - base
}

fn round() {
    let pool = Pool::new(4);
    pool.run(|k| {
        black_box(k);
    });
    drop(pool);
}

fn panicking_round() {
    let pool = Pool::new(4);
    let caught = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        pool.run(|k| {
            black_box(k);
            panic!("worker 故意炸");
        });
    }));
    assert!(caught.is_err(), "worker panic 必须传到调用方");
    drop(pool);
}

#[test]
fn repeated_pool_lifecycle_returns_to_alloc_baseline() {
    let recreated = measure(32, round);
    assert!(
        recreated.abs() <= 2048,
        "32 轮建/跑/丢后堆上残留 {recreated} 字节：worker 的 Arc/句柄没落地"
    );

    let pool = Pool::new(4);
    let reused = measure(64, || {
        pool.run(|k| {
            black_box(k);
        });
    });
    drop(pool);
    assert!(
        reused.abs() <= 1024,
        "同一个池跑 64 轮后堆上残留 {reused} 字节：作业盒没释放"
    );

    let prev = std::panic::take_hook();
    std::panic::set_hook(Box::new(|_| {}));
    let panicked = measure(16, panicking_round);
    std::panic::set_hook(prev);
    assert!(
        panicked.abs() <= 2048,
        "16 轮 panic 收尾后堆上残留 {panicked} 字节：展开路径跳过了销账"
    );
}
