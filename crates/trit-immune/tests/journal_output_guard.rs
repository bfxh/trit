//! journal 写入闸门回归：日志本体、备份与快照都不能写穿符号链接/硬链接目标。

use std::fs;
use std::path::{Path, PathBuf};
use trit_immune::Journal;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-immune-guard-{}-{tag}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn journal_path(root: &Path) -> PathBuf {
    root.join("repo.tritj")
}

#[test]
fn open_rejects_hardlink_journal_and_keeps_victim() {
    let root = scratch("open-hardlink");
    let path = journal_path(&root);
    drop(Journal::create(&path, "main").unwrap());

    let victim = root.join("victim.txt");
    let linked = root.join("linked.tritj");
    fs::write(&victim, b"ORIGINAL").unwrap();
    fs::hard_link(&victim, &linked).unwrap();

    assert!(Journal::open(&linked).is_err(), "硬链接日志必须拒绝");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    fs::remove_dir_all(&root).unwrap();
}

#[test]
fn backup_and_snapshot_reject_hardlink_targets() {
    let root = scratch("hardlink-targets");
    let path = journal_path(&root);
    let j = Journal::create(&path, "main").unwrap();
    let backup = path.with_extension("journal.backup");
    let snapshot = path.with_extension("snapshot");
    let victim = root.join("victim.txt");
    fs::write(&victim, b"ORIGINAL").unwrap();
    fs::hard_link(&victim, &backup).unwrap();
    fs::hard_link(&victim, &snapshot).unwrap();

    assert!(j.backup().is_err(), "备份目标为硬链接时必须拒绝");
    assert!(j.snapshot().is_err(), "快照目标为硬链接时必须拒绝");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    fs::remove_dir_all(&root).unwrap();
}

#[cfg(unix)]
#[test]
fn snapshot_rejects_symlink_target_and_keeps_victim() {
    let root = scratch("snapshot-symlink");
    let path = journal_path(&root);
    let j = Journal::create(&path, "main").unwrap();
    let snapshot = path.with_extension("snapshot");
    let victim = root.join("victim.txt");
    fs::write(&victim, b"ORIGINAL").unwrap();
    std::os::unix::fs::symlink(&victim, &snapshot).unwrap();

    assert!(j.snapshot().is_err(), "快照目标为符号链接时必须拒绝");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    fs::remove_dir_all(&root).unwrap();
}
