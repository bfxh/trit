//! 作业句柄：`Box<dyn Fn>` 包一层再进 `Arc`。
//!
//! 为什么要这一层：`Arc<dyn Fn(usize)>` 依赖 `CoerceUnsized`，loom 的 `Arc` 没有；
//! 包成 sized 的 `Job` 后，std/loom 两种 `Arc` 都能直接持有它。

pub(crate) struct Job(Box<dyn Fn(usize) + Send + Sync>);

impl Job {
    pub(crate) fn new<F: Fn(usize) + Send + Sync + 'static>(f: F) -> Self {
        Job(Box::new(f))
    }

    pub(crate) fn call(&self, k: usize) {
        (self.0)(k)
    }
}
