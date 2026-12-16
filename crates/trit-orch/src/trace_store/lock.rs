//! 跨进程写锁：日志路径旁的 `.lock` 文件 + 操作系统文件锁。
//!
//! 旧实现用 `create_new` 建文件、按 mtime 回收：持有者活过 300s 会被另一个写者
//! 判成陈旧并删锁，`Drop` 还会无条件删路径，存在两个写者同时 append 的窗口。
//! 现在用 [`File::try_lock`]（Rust 1.89 稳定）：锁跟着打开的句柄走，进程退出或
//! 崩溃由内核释放，不再依赖 mtime / pid，也不会误删别人的锁。

use std::fs::{File, OpenOptions, TryLockError};
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant};

use crate::Error;

#[path = "lock_support.rs"]
mod support;
pub(super) use support::path_lock;

const LOCK_TIMEOUT: Duration = Duration::from_secs(60);

/// 跨进程锁的 RAII guard；Drop 时 `unlock` 并关闭句柄。
#[derive(Debug)]
pub(crate) struct FileLock {
    _file: File,
}

impl FileLock {
    pub(crate) fn acquire(log: &Path) -> Result<Self, Error> {
        Self::acquire_with_timeout(log, LOCK_TIMEOUT)
    }

    fn acquire_with_timeout(log: &Path, timeout: Duration) -> Result<Self, Error> {
        let mut name = log.as_os_str().to_os_string();
        name.push(".lock");
        let path = PathBuf::from(name);
        if let Some(parent) = path.parent()
            && !parent.as_os_str().is_empty()
        {
            std::fs::create_dir_all(parent).map_err(|error| Error::TraceIo {
                path: parent.display().to_string(),
                message: error.to_string(),
            })?;
        }
        // 读 + 写：Windows 的 LockFileEx 不接受只开 append 的句柄。
        let file = OpenOptions::new()
            .read(true)
            .write(true)
            .create(true)
            .truncate(false)
            .open(&path)
            .map_err(|error| Error::TraceIo {
                path: path.display().to_string(),
                message: error.to_string(),
            })?;
        let started = Instant::now();
        loop {
            match file.try_lock() {
                Ok(()) => return Ok(Self { _file: file }),
                Err(TryLockError::WouldBlock) => {
                    if started.elapsed() >= timeout {
                        return Err(Error::TraceIo {
                            path: path.display().to_string(),
                            message: "timed out waiting for cross-process trace lock".into(),
                        });
                    }
                    std::thread::sleep(support::RETRY);
                }
                Err(TryLockError::Error(error)) => {
                    return Err(Error::TraceIo {
                        path: path.display().to_string(),
                        message: error.to_string(),
                    });
                }
            }
        }
    }
}

impl Drop for FileLock {
    fn drop(&mut self) {
        let _ = self._file.unlock();
    }
}

#[cfg(test)]
#[path = "lock_age_test.rs"]
mod tests;
