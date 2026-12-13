//! 线程句柄与 `spawn`：std 与 loom 的唯一开关。

#[cfg(feature = "loom")]
pub(crate) type Handle = loom::thread::JoinHandle<()>;
#[cfg(not(feature = "loom"))]
pub(crate) type Handle = std::thread::JoinHandle<()>;

#[cfg(feature = "loom")]
pub(crate) fn spawn<F: FnOnce() + Send + 'static>(f: F) -> Handle {
    loom::thread::spawn(f)
}
#[cfg(not(feature = "loom"))]
pub(crate) fn spawn<F: FnOnce() + Send + 'static>(f: F) -> Handle {
    std::thread::spawn(f)
}
