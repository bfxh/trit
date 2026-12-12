//! CLI 写锁：`--out` / `--log` 上的操作系统互斥锁与释放判据。
//!
//! 锁跟着打开的句柄走（`File::try_lock`），进程退出或被 kill 都由内核释放；
//! 判据是「别的进程能再拿到独占锁」，不是「`.lock` 路径消失」。年龄相关的回归
//! 在 `lock_age.rs`。

mod common;

use common::{fixture, hold, patch_run, temp_dir};
use std::fs::OpenOptions;

#[test]
fn out_lock_blocks_patch() {
    let dir = temp_dir("out");
    let (source, patch) = fixture(&dir);
    let out = dir.join("edited.wsp");
    let holder = hold(&dir.join("edited.wsp.lock"), 4242);
    let output = patch_run(&source, &patch, &out, None, "100");
    assert!(!output.status.success());
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert!(stderr.contains("锁定"), "stderr: {stderr}");
    assert!(stderr.contains("超时"), "stderr: {stderr}");
    // 只有 Unix 能在持锁期间读到持有者记录；Windows 会报「持有者未知」。
    #[cfg(unix)]
    assert!(stderr.contains("pid=4242"), "stderr: {stderr}");
    assert!(!out.exists());
    drop(holder);
}

#[test]
fn log_lock_blocks_patch() {
    let dir = temp_dir("log");
    let (source, patch) = fixture(&dir);
    let out = dir.join("edited.wsp");
    let log = dir.join("audit.jsonl");
    let holder = hold(&dir.join("audit.jsonl.lock"), 4243);
    let output = patch_run(&source, &patch, &out, Some(&log), "100");
    assert!(!output.status.success());
    assert!(String::from_utf8_lossy(&output.stderr).contains("锁定"));
    assert!(!out.exists());
    drop(holder);
}

/// 释放的判据是「别人能再拿到独占锁」，不是「路径消失」：删锁文件才会制造
/// 读者看到文件消失的空窗，所以实现故意把空的 `.lock` 留在原地当会合点。
#[test]
fn successful_patch_releases_locks() {
    let dir = temp_dir("ok");
    let (source, patch) = fixture(&dir);
    let out = dir.join("edited.wsp");
    let log = dir.join("audit.jsonl");
    let output = patch_run(&source, &patch, &out, Some(&log), "100");
    assert!(
        output.status.success(),
        "stderr: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    assert!(out.exists());
    assert!(log.exists());
    for name in ["edited.wsp.lock", "audit.jsonl.lock"] {
        let file = OpenOptions::new()
            .read(true)
            .write(true)
            .open(dir.join(name))
            .unwrap_or_else(|error| panic!("{name} 应留在原地作为会合点：{error}"));
        assert!(file.try_lock().is_ok(), "{name}：写命令退出后锁必须已释放");
    }
}
