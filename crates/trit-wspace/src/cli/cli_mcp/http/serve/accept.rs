//! accept 错误的瞬时/资源耗尽分类与短暂退避：避免耗尽 fd 或内存时监听循环直接退出。

use std::io;
use std::time::Duration;

pub(super) fn transient(error: &io::Error) -> bool {
    matches!(
        error.kind(),
        io::ErrorKind::Interrupted
            | io::ErrorKind::ConnectionAborted
            | io::ErrorKind::ConnectionReset
    ) || resource(error)
}

#[cfg(unix)]
fn resource(error: &io::Error) -> bool {
    matches!(error.raw_os_error(), Some(12 | 23 | 24 | 105))
}

#[cfg(windows)]
fn resource(error: &io::Error) -> bool {
    matches!(error.raw_os_error(), Some(8 | 14 | 10014 | 10024 | 10055))
}

#[cfg(not(any(unix, windows)))]
fn resource(_error: &io::Error) -> bool {
    false
}

pub(super) fn pause(error: &io::Error) {
    if resource(error) {
        std::thread::sleep(Duration::from_millis(10));
    }
}
