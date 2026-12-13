//! 监听循环本体（从 `conn.rs` 拆出）：每连接一线程、并发位记账、线程起不来就还位。

use std::io;
use std::net::{TcpListener, TcpStream};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Arc;
use std::thread::Builder;

use super::{admit, guard, MAX_CONN, REQUEST_WAIT};

/// 起监听循环：每连接一线程，先判并发上限、设读写超时，再交给 handler。
pub(crate) fn serve<H>(listener: TcpListener, handler: H)
where
    H: Fn(TcpStream) + Clone + Send + Sync + 'static,
{
    let live = Arc::new(AtomicUsize::new(0));
    std::thread::spawn(move || {
        for stream in listener.incoming() {
            let Ok(stream) = stream else { continue };
            if !admit(&live, MAX_CONN) {
                continue; // 超上限：drop 即关闭，不占线程
            }
            let _ = stream.set_read_timeout(Some(REQUEST_WAIT));
            let _ = stream.set_write_timeout(Some(REQUEST_WAIT));
            let slot = Arc::clone(&live);
            let handler = handler.clone();
            // `std::thread::spawn` 起不来会 panic，整个 accept 循环跟着一起死；`Builder` 只返回 Err。
            let spawned =
                Builder::new().spawn(move || guard::run_guarded(&slot, move || handler(stream)));
            if account(spawned, &live).is_err() {
                std::thread::sleep(REQUEST_WAIT / 1000); // 真起不来时别把 accept 循环烧成忙等
            }
        }
    });
}

/// 线程起不来（EAGAIN / 线程上限）就把 `admit` 占的并发位还回去：
/// 不还就只增不减，256 次失败后服务端永久拒绝所有新连接。
fn account<T>(spawned: io::Result<T>, live: &AtomicUsize) -> io::Result<T> {
    if spawned.is_err() {
        live.fetch_sub(1, Ordering::SeqCst);
    }
    spawned
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn spawn_failure_returns_the_slot() {
        let live = AtomicUsize::new(1);
        let boom: io::Result<()> = Err(io::Error::other("线程起不来"));
        assert!(account(boom, &live).is_err());
        assert_eq!(live.load(Ordering::SeqCst), 0, "spawn 失败后并发位没归还");
    }

    #[test]
    fn successful_spawn_keeps_the_slot() {
        let live = AtomicUsize::new(1);
        assert!(account::<()>(Ok(()), &live).is_ok());
        assert_eq!(
            live.load(Ordering::SeqCst),
            1,
            "成功起的线程由自己归还，别提前减"
        );
    }
}
