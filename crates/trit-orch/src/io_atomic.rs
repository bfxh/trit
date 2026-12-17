//! 原子替换：临时文件写完后直接 rename 到目标。
//! `std::fs::rename` 在 Unix 是原子替换，在 Windows 走 `MoveFileExW` +
//! `MOVEFILE_REPLACE_EXISTING`，目标存在也能直接换。**不要先删目标**：删除与
//! rename 之间的窗口会让读者看到文件消失，并发写者还会互删对方刚写好的产物。
//! Windows 唯一需要处理的是目标被别的进程占用（sharing violation），短暂重试；
//! 重试仍失败就 fail-closed，保留目标原样。
use std::io;
use std::path::Path;
use std::time::Duration;

/// Windows 上被占用时的重试预算：20 × 10 ms。
const RETRY_LIMIT: usize = 20;
const RETRY_PAUSE: Duration = Duration::from_millis(10);

/// 把 `temp` 换成 `dest`。失败时清掉 `temp`，绝不碰 `dest`。
pub(crate) fn replace_file(temp: &Path, dest: &Path) -> io::Result<()> {
    let mut attempts = 0usize;
    loop {
        match std::fs::rename(temp, dest) {
            Ok(()) => return Ok(()),
            Err(error)
                if cfg!(windows)
                    && error.kind() == io::ErrorKind::PermissionDenied
                    && attempts < RETRY_LIMIT =>
            {
                attempts += 1;
                std::thread::sleep(RETRY_PAUSE);
            }
            Err(error) => {
                let _ = std::fs::remove_file(temp);
                return Err(error);
            }
        }
    }
}

#[path = "io_append.rs"]
mod io_append;
/// 安全写、拒绝链接、原子落盘与临时名分配都在这里。
#[path = "io_secure.rs"]
mod io_secure;
pub(crate) use io_append::append_synced;
#[cfg(test)]
pub(crate) use io_secure::NEXT_TEMP;
pub(crate) use io_secure::{ensure_parent, reject, trace_reject, trace_write, write_synced};

#[cfg(test)]
#[path = "io_atomic_tests.rs"]
mod tests;
