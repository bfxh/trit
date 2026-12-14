//! 监听循环本体（从 `conn.rs` 拆出）：每连接一线程、并发位记账、线程起不来就还位。

use std::io;
use std::net::{TcpListener, TcpStream};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Arc;
use std::thread::Builder;
use std::time::Duration;

use super::{admit, guard, MAX_CONN, REQUEST_WAIT};

/// accept 出错的退避：`EMFILE`/`ENFILE` 会连着返回 `Err`，不退避就把循环烧成 100% CPU 忙等。
const ACCEPT_RETRY: Duration = Duration::from_millis(20);

/// 每连接一线程；监听线程本身起不来要返回 `Err`，别交了绑定地址却没在听。
pub(crate) fn serve<H>(listener: TcpListener, handler: H) -> io::Result<()>
where
    H: Fn(TcpStream) + Clone + Send + Sync + 'static,
{
    let live = Arc::new(AtomicUsize::new(0));
    let accept = move || listener.accept().map(|(stream, _)| stream);
    Builder::new()
        .spawn(move || accept_loop(accept, &live, handler))
        .map(|_| ())
}

/// accept 循环：一条连接一个线程，`admit` 占位、`guard` 保证 panic 也还位。
fn accept_loop<A, H>(mut accept: A, live: &Arc<AtomicUsize>, handler: H)
where
    A: FnMut() -> io::Result<TcpStream>,
    H: Fn(TcpStream) + Clone + Send + Sync + 'static,
{
    loop {
        match accept() {
            Ok(stream) => spawn_one(stream, live, &handler),
            Err(e) if e.kind() == io::ErrorKind::Interrupted => continue, // 信号打断，不是资源耗尽
            Err(_) => std::thread::sleep(ACCEPT_RETRY),
        }
    }
}

/// 单个连接：占位 → 设超时 → 起线程；线程起不来（EAGAIN/线程上限）就把占的位置还回去。
fn spawn_one<H>(stream: TcpStream, live: &Arc<AtomicUsize>, handler: &H)
where
    H: Fn(TcpStream) + Clone + Send + Sync + 'static,
{
    if !admit(live, MAX_CONN) {
        return; // 超上限：drop 即关闭，不占线程
    }
    let _ = stream.set_read_timeout(Some(REQUEST_WAIT));
    let _ = stream.set_write_timeout(Some(REQUEST_WAIT));
    let slot = Arc::clone(live);
    let handler = handler.clone();
    let spawned = Builder::new().spawn(move || guard::run_guarded(&slot, move || handler(stream)));
    if account(spawned, live).is_err() {
        std::thread::sleep(REQUEST_WAIT / 1000); // 真起不来时别把 accept 循环烧成忙等
    }
}

/// 线程起不来（EAGAIN/线程上限）就把 `admit` 占的并发位还回去，否则 256 次后永久拒连。
fn account<T>(spawned: io::Result<T>, live: &AtomicUsize) -> io::Result<T> {
    spawned.inspect_err(|_| {
        live.fetch_sub(1, Ordering::SeqCst);
    })
}
#[cfg(test)]
#[path = "listen_tests.rs"]
mod tests;
