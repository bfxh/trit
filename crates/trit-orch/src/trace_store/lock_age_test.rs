//! 回归测试：活锁不能被 mtime 当成陈旧锁回收。

use super::*;
use std::fs::{self, FileTimes, OpenOptions};
use std::time::{Duration, SystemTime};

/// A live OS lock must not be reaped just because the `.lock` file looks old.
/// The previous create_new + mtime reaper deleted the path after 300s, so a
/// slow writer could lose its lock while still appending.
#[test]
fn live_lock_is_not_reaped_by_age() {
    let dir = std::env::temp_dir().join(format!("trit-orch-lock-age-{}", std::process::id()));
    fs::create_dir_all(&dir).unwrap();
    let log = dir.join("trace.jsonl");
    let mut name = log.as_os_str().to_os_string();
    name.push(".lock");
    let lock_path = PathBuf::from(name);
    let holder = OpenOptions::new()
        .read(true)
        .write(true)
        .create(true)
        .truncate(false)
        .open(&lock_path)
        .unwrap();
    holder
        .try_lock()
        .expect("test holder must take the OS lock");
    holder
        .set_times(
            FileTimes::new().set_modified(SystemTime::now() - Duration::from_secs(25 * 3600)),
        )
        .unwrap();

    let started = Instant::now();
    let error = FileLock::acquire_with_timeout(&log, Duration::from_millis(150))
        .expect_err("a live lock must not be stolen");
    assert!(
        started.elapsed() >= Duration::from_millis(140),
        "acquire returned too early: {error}"
    );
    drop(holder);
    let _ = fs::remove_dir_all(&dir);
}
