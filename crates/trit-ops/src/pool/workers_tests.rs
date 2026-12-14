//! worker 起停的三条硬约束：线程数与 `pending` 对得上、无作业的唤醒不递减、建池半途失败必须回收。
use std::time::Duration;

use super::super::Pool;
use super::*;

#[test]
fn start_brings_up_one_worker_per_extra_thread() {
    let shared = Arc::new(Shared::new());
    let handles = start(&shared, 4);
    assert_eq!(handles.len(), 3, "4 线程池应起 3 个 worker");
    stop(&shared, handles);
    assert_eq!(shared.alive(), 0, "stop 返回后仍有 worker 在转：线程泄漏");
}

#[test]
fn waking_without_a_job_does_not_underflow_pending() {
    let pool = Pool::new(3);
    pool.run(|_| {});
    // 只 bump epoch、不装作业：这正是 `Drop` 唤醒 worker 的形状。
    pool.shared.epoch.fetch_add(1, Ordering::Release);
    std::thread::sleep(Duration::from_millis(50));
    assert_eq!(
        pool.shared.pending.load(Ordering::Acquire),
        0,
        "无作业的唤醒也递减 pending ⇒ 回绕"
    );
}

#[test]
fn spawn_failure_reaps_already_started_workers() {
    let shared = Arc::new(Shared::new());
    let mut started = 0u32;
    // 第 3 个必失败：前 2 个已经起来了，回收责任落在 `start_with` 的 Err 分支。
    let caught = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        start_with(&shared, 4, |body| {
            if started == 2 {
                return Err(std::io::Error::other("注入：第 3 个 worker 起不来"));
            }
            started += 1;
            std::thread::Builder::new().spawn(body)
        })
    }));
    assert!(caught.is_err(), "起不来必须炸，不能返回半池");
    // 数 `strong_count` 而不是 `alive`：worker 还没起跑时 `alive` 读到 0，会漏判这次泄漏。
    assert_eq!(Arc::strong_count(&shared), 1, "worker 泄漏");
}
