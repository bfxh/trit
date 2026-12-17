//! CLI 写锁：`--out` / `--log` 路径旁的 `.lock` 文件 + 操作系统文件锁。
//!
//! 旧实现用 `create_new`（`O_EXCL`）+ mtime 判陈旧：持有者活过阈值就被别的进程删锁，两个写者
//! 能同时读-改-写同一工件。现改用 [`File::try_lock`]：锁跟句柄走，崩溃由内核释放；pid 只用于诊断。

use std::fs::{self, File, OpenOptions, TryLockError};
use std::io::{Seek, Write};
use std::path::{Path, PathBuf};
use std::thread;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

const DEFAULT_WAIT_MS: u64 = 2_000;
const POLL_MS: u64 = 50;

/// 一个持有中的锁；`Drop` 时 `unlock` 并关闭句柄，不删锁文件。
#[derive(Debug)]
pub(crate) struct ArtifactLock {
    _file: File,
}

impl Drop for ArtifactLock {
    fn drop(&mut self) {
        let _ = self._file.unlock();
    }
}

/// 扫描 CLI 参数里的 `--out` / `--log`，按路径字典序加锁（避免死锁）。
pub(crate) fn acquire_cli(args: &[String]) -> Result<Vec<ArtifactLock>, String> {
    let mut paths = Vec::new();
    let mut index = 0;
    while index < args.len() {
        if matches!(args[index].as_str(), "--out" | "--log") {
            if let Some(raw) = args.get(index + 1)
                && raw != "-"
                && !raw.is_empty()
            {
                let path = PathBuf::from(raw);
                paths.push(std::path::absolute(&path).unwrap_or(path));
            }
            index += 2;
        } else {
            index += 1;
        }
    }
    paths.sort();
    paths.dedup();
    let wait = Duration::from_millis(wait_ms());
    let mut locks = Vec::with_capacity(paths.len());
    for path in paths {
        locks.push(acquire(&path, wait)?);
    }
    Ok(locks)
}
fn acquire(path: &Path, wait: Duration) -> Result<ArtifactLock, String> {
    let lock_path = lock_path(path);
    if let Some(parent) = lock_path.parent().filter(|p| !p.as_os_str().is_empty()) {
        trit_fsguard::dir::ensure_dir(parent, "锁文件")
            .map_err(|error| format!("{}: {error}", parent.display()))?;
    }
    trit_fsguard::reject_output(&lock_path, "锁文件")
        .map_err(|error| format!("{}: {error}", lock_path.display()))?;
    // 读 + 写：Windows 的 LockFileEx 不接受只写/只建的句柄。
    let mut file = OpenOptions::new()
        .read(true)
        .write(true)
        .create(true)
        .truncate(false)
        .open(&lock_path)
        .map_err(|error| format!("{}: {error}", lock_path.display()))?;
    let started = Instant::now();
    loop {
        match file.try_lock() {
            Ok(()) => {
                write_holder(&mut file);
                return Ok(ArtifactLock { _file: file });
            }
            Err(TryLockError::WouldBlock) => {
                if started.elapsed() >= wait {
                    let holder = match fs::read_to_string(&lock_path) {
                        Ok(text) => text.trim().replace('\n', " "),
                        // Windows 的排他锁会挡住别的句柄读：取不到记录就如实说未知，不猜持有者。
                        Err(_) => "持有者未知".to_string(),
                    };
                    return Err(format!(
                        "{} 被另一个进程锁定（{}）：等待 {} ms 超时（锁文件 {}）",
                        path.display(),
                        holder,
                        wait.as_millis(),
                        lock_path.display()
                    ));
                }
                thread::sleep(Duration::from_millis(POLL_MS));
            }
            Err(TryLockError::Error(error)) => {
                return Err(format!("{}: {error}", lock_path.display()));
            }
        }
    }
}

/// 把持有者写进锁文件，只为让等待方在超时报错里点名；写失败不影响互斥本身。
fn write_holder(file: &mut File) {
    // SAFETY: 只有 `try_lock` 成功后才走到这里，此刻文件由本句柄独占，截断不会与别人的写交错。
    let _ = file.rewind();
    let _ = file.set_len(0);
    let _ = writeln!(file, "pid={}\nunix_ms={}", std::process::id(), unix_ms());
    let _ = file.flush();
}

fn wait_ms() -> u64 {
    std::env::var("TRIT_LOCK_WAIT_MS")
        .ok()
        .and_then(|raw| raw.parse().ok())
        .unwrap_or(DEFAULT_WAIT_MS)
}

fn lock_path(path: &Path) -> PathBuf {
    let mut name = path.as_os_str().to_os_string();
    name.push(".lock");
    PathBuf::from(name)
}

fn unix_ms() -> u128 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |duration| duration.as_millis())
}
