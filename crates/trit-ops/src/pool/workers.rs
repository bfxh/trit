//! worker 的起停：`std::thread::spawn` 起不来是 panic 不是 Err。
//!
//! `Pool::new` 循环里第 k 个 worker 建失败时，前 k-1 个已经握着 `Arc<Shared>` 在自旋；panic
//! 展开只放掉 `Pool`，那些线程没人停表、没人 join ⇒ 线程 + 默认 8 MiB 栈永久留下，还一直烧
//! CPU。这里改用 `Builder::spawn` 拿到 `Err`，先停表并 join 已起的，再把失败抛上去：建池失败
//! 就是整次建池失败（没有降级形态），但不能顺带漏掉半个池的线程。

use super::{Arc, Ordering, Shared};

#[cfg(feature = "loom")]
pub(crate) type Handle = loom::thread::JoinHandle<()>;
#[cfg(not(feature = "loom"))]
pub(crate) type Handle = std::thread::JoinHandle<()>;

/// 起 `n - 1` 个 worker（`n` 含调用方线程）。
#[cfg(feature = "loom")]
pub(crate) fn start(shared: &Arc<Shared>, n: usize) -> Vec<Handle> {
    (1..n)
        .map(|k| {
            let worker = Arc::clone(shared);
            loom::thread::Builder::new()
                .spawn(move || Shared::worker_loop(worker, k))
                .expect("loom 线程起不来：模型检查环境异常")
        })
        .collect()
}

/// 起 `n - 1` 个 worker（`n` 含调用方线程）；任何一个起不来就先 [`stop`] 已起的，再 panic。
#[cfg(not(feature = "loom"))]
pub(crate) fn start(shared: &Arc<Shared>, n: usize) -> Vec<Handle> {
    let mut handles = Vec::with_capacity(n.saturating_sub(1));
    for k in 1..n {
        let worker = Arc::clone(shared);
        match std::thread::Builder::new().spawn(move || Shared::worker_loop(worker, k)) {
            Ok(handle) => handles.push(handle),
            Err(err) => {
                stop(shared, handles);
                panic!("线程池第 {k}/{n} 个 worker 起不来：{err}");
            }
        }
    }
    handles
}

/// 停表 + bump epoch + join：自旋中的 worker 看到 `stopped` 直接返回，正在跑的跑完这轮也会看到。
pub(crate) fn stop(shared: &Arc<Shared>, handles: Vec<Handle>) {
    shared.stopped.store(true, Ordering::Release);
    shared.epoch.fetch_add(1, Ordering::Release);
    for handle in handles {
        let _ = handle.join();
    }
}

#[cfg(all(test, not(feature = "loom")))]
mod tests {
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
        std::thread::sleep(std::time::Duration::from_millis(50));
        assert_eq!(
            pool.shared.pending.load(Ordering::Acquire),
            0,
            "没领到作业的唤醒也递减 pending（回绕成 usize::MAX ⇒ wait_pending 永久自旋）"
        );
    }
}
