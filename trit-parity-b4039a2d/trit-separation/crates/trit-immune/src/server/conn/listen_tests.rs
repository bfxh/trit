//! 监听循环的两条硬约束：accept 出错必须退避、spawn 失败必须还回并发位。

use super::*;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::time::Instant;

#[test]
fn account_keeps_the_slot_balance() {
    let live = AtomicUsize::new(1);
    assert!(account::<()>(Ok(()), &live).is_ok());
    assert_eq!(
        live.load(Ordering::SeqCst),
        1,
        "成功起的线程自己归还，别提前减"
    );
    let boom: io::Result<()> = Err(io::Error::other("线程起不来"));
    assert!(account(boom, &live).is_err());
    assert_eq!(live.load(Ordering::SeqCst), 0, "spawn 失败后并发位没归还");
}

#[test]
fn accept_error_backs_off_instead_of_spinning() {
    // `EMFILE` 会连着返回 `Err`：退避为零就是 100% CPU 的忙等。两次 Err 至少睡两次。
    let live = Arc::new(AtomicUsize::new(0));
    let started = Instant::now();
    let caught = catch_unwind(AssertUnwindSafe(|| {
        let mut calls = 0u32;
        accept_loop(
            || {
                calls += 1;
                if calls > 2 {
                    panic!("停"); // 停掉这个永不返回的循环
                }
                Err(io::Error::other("EMFILE"))
            },
            &live,
            |_: TcpStream| {},
        )
    }));
    assert!(caught.is_err(), "看门用 panic 没生效");
    assert!(
        ACCEPT_RETRY >= Duration::from_millis(5),
        "退避太小，等于忙等"
    );
    assert!(
        started.elapsed() >= 2 * ACCEPT_RETRY,
        "accept 出错没有退避（退避为零即忙等）"
    );
}
