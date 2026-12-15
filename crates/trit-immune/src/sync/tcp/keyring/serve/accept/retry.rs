//! accept 的退避与上限：fd 耗尽（`EMFILE`/`ENFILE`）会让 `accept` 连着返 `Err`，
//! 不退避就是把常驻服务的监听循环烧成 100% CPU 忙等；但也不能无限重试——监听器真坏了
//! 要如实把错误交出去，别让 `serve` 停在"假活"状态。
//!
//! 上限按「连续 N 次 + 每次 20ms」算，≈0.5s：长到能熬过一次 fd 抖动，短到关监听器时
//! 不会迟迟不返回。

use std::io;
use std::net::{SocketAddr, TcpListener, TcpStream};
use std::thread;
use std::time::Duration;

/// 单次重试前退的时长。
const ACCEPT_RETRY: Duration = Duration::from_millis(20);
/// 连续失败多少次才放弃（含最后一次不带 sleep 的尝试）。
const ACCEPT_RETRIES: u32 = 25;

/// 接一条连接：瞬时错误退避重试，连续 `ACCEPT_RETRIES` 次仍失败才把最后一个错误交出去。
pub(super) fn accept(listener: &TcpListener) -> io::Result<(TcpStream, SocketAddr)> {
    accept_with(|| listener.accept())
}

/// 同 [`accept`]，但把"再试一次"抽成闭包，好让用例用假 accept 验退避与上限。
fn accept_with<A>(mut try_accept: A) -> io::Result<(TcpStream, SocketAddr)>
where
    A: FnMut() -> io::Result<(TcpStream, SocketAddr)>,
{
    for _ in 1..ACCEPT_RETRIES {
        if let Ok(pair) = try_accept() {
            return Ok(pair);
        }
        thread::sleep(ACCEPT_RETRY);
    }
    try_accept()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::cell::Cell;
    use std::time::Instant;

    #[test]
    fn transient_errors_are_retried_with_backoff() {
        let calls = Cell::new(0u32);
        let started = Instant::now();
        let out = accept_with(|| {
            calls.set(calls.get() + 1);
            Err(io::Error::other("EMFILE"))
        });
        assert!(out.is_err(), "连续失败到上限要如实返回错误");
        assert_eq!(calls.get(), ACCEPT_RETRIES, "重试次数与常量对不上");
        assert!(
            started.elapsed() >= (ACCEPT_RETRIES - 1) * ACCEPT_RETRY,
            "出错没退避（退避为零就是忙等）"
        );
    }

    #[test]
    fn success_is_not_retried() {
        let listener = TcpListener::bind("127.0.0.1:0").expect("绑定回环");
        let _client =
            TcpStream::connect(listener.local_addr().expect("取本地地址")).expect("回环连上");
        let calls = Cell::new(0u32);
        let out = accept_with(|| {
            calls.set(calls.get() + 1);
            listener.accept()
        });
        assert!(out.is_ok(), "已排队的连接应直接接到");
        assert_eq!(calls.get(), 1, "第一条就成功，不该多试一次");
    }
}
