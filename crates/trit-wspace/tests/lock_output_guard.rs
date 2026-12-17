//! CLI 锁文件写盘闸门：`.lock` 不得是符号链接/硬链接，避免写持有者时写穿受害者。

mod common;

use common::{fixture, patch_run, temp_dir};
use std::path::PathBuf;

fn lock_path(target: &std::path::Path) -> PathBuf {
    let mut name = target.as_os_str().to_os_string();
    name.push(".lock");
    PathBuf::from(name)
}

#[test]
fn patch_rejects_hardlinked_out_lock() {
    let dir = temp_dir("guard-hardlink");
    let (source, patch) = fixture(&dir);
    let out = dir.join("edited.wsp");
    let lock = lock_path(&out);
    let victim = dir.join("victim.txt");
    std::fs::write(&victim, "ORIGINAL").unwrap();
    std::fs::hard_link(&victim, &lock).unwrap();

    let output = patch_run(&source, &patch, &out, None, "100");
    assert!(!output.status.success(), "硬链接锁文件必须拒绝");
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert!(stderr.contains("硬链接"), "stderr: {stderr}");
    assert_eq!(std::fs::read_to_string(&victim).unwrap(), "ORIGINAL");
    assert!(!out.exists(), "被拒绝时不得写出目标文件");
    let _ = std::fs::remove_dir_all(&dir);
}

#[cfg(unix)]
#[test]
fn patch_rejects_symlinked_log_lock() {
    use std::os::unix::fs::symlink;

    let dir = temp_dir("guard-symlink");
    let (source, patch) = fixture(&dir);
    let out = dir.join("edited.wsp");
    let log = dir.join("audit.jsonl");
    let lock = lock_path(&log);
    let victim = dir.join("victim.jsonl");
    std::fs::write(&victim, "ORIGINAL").unwrap();
    symlink(&victim, &lock).unwrap();

    let output = patch_run(&source, &patch, &out, Some(&log), "100");
    assert!(!output.status.success(), "符号链接锁文件必须拒绝");
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert!(stderr.contains("符号链接"), "stderr: {stderr}");
    assert_eq!(std::fs::read_to_string(&victim).unwrap(), "ORIGINAL");
    assert!(!out.exists(), "被拒绝时不得写出目标文件");
    let _ = std::fs::remove_dir_all(&dir);
}
