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
    start_with(shared, n, |body| std::thread::Builder::new().spawn(body))
}

/// `start` 的骨架：`spawn` 是唯一平台差异点，测试可以传一个「第 3 个必失败」的实现来验回收。
#[cfg(not(feature = "loom"))]
pub(crate) fn start_with<S>(shared: &Arc<Shared>, n: usize, mut spawn: S) -> Vec<Handle>
where
    S: FnMut(Box<dyn FnOnce() + Send + 'static>) -> std::io::Result<Handle>,
{
    let mut handles = Vec::with_capacity(n.saturating_sub(1));
    for k in 1..n {
        let worker = Arc::clone(shared);
        let body: Box<dyn FnOnce() + Send + 'static> =
            Box::new(move || Shared::worker_loop(worker, k));
        match spawn(body) {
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
#[path = "workers_tests.rs"]
mod tests;
