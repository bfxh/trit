//! `trit_fsguard::save`：原子覆盖与追加都先过链接闸门；硬链接/符号链接目标写不穿。

use std::io::Write as _;
use std::path::{Path, PathBuf};
use trit_fsguard::save::{append, write};

/// 测试夹具必须绕过闸门造受害者/硬链接，用 OpenOptions 避免触发裸写棘轮。
fn raw_write(path: &Path, body: &[u8]) {
    std::fs::OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .open(path)
        .unwrap()
        .write_all(body)
        .unwrap();
}

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-save-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn writes_plain_file() {
    let dir = scratch("plain");
    let out = dir.join("w.tpc");
    write(&out, b"weights", "模型").unwrap();
    assert_eq!(std::fs::read(&out).unwrap(), b"weights");
    std::fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn replaces_existing_regular_file_and_leaves_no_tmp() {
    let dir = scratch("replace");
    let out = dir.join("w.tpc");
    raw_write(&out, b"old");
    write(&out, b"new", "模型").unwrap();
    assert_eq!(std::fs::read(&out).unwrap(), b"new");
    let stray: Vec<_> = std::fs::read_dir(&dir)
        .unwrap()
        .map(|e| e.unwrap().file_name())
        .filter(|n| n.to_string_lossy().contains("trit-tmp"))
        .collect();
    assert!(stray.is_empty(), "残留临时文件: {stray:?}");
    std::fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn refuses_hardlink_and_keeps_victim() {
    let dir = scratch("hardlink");
    let victim = dir.join("victim.tpc");
    let out = dir.join("w.tpc");
    raw_write(&victim, b"ORIGINAL");
    std::fs::hard_link(&victim, &out).unwrap();

    let err = write(&out, b"REPLACED", "模型").unwrap_err();
    assert!(err.contains("硬链接"), "{err}");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn refuses_directory() {
    let dir = scratch("dir");
    assert!(write(&dir, b"x", "模型").is_err());
    std::fs::remove_dir_all(&dir).unwrap();
}

#[cfg(unix)]
#[test]
fn refuses_symlink() {
    let dir = scratch("symlink");
    let victim = dir.join("victim.tpc");
    let out = dir.join("w.tpc");
    raw_write(&victim, b"ORIGINAL");
    std::os::unix::fs::symlink(&victim, &out).unwrap();

    assert!(write(&out, b"REPLACED", "模型").is_err());
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn appends_plain_and_refuses_hardlink() {
    let dir = scratch("append");
    let ledger = dir.join("ledger.txt");
    append(&ledger, b"one\n", "账本").unwrap();
    append(&ledger, b"two\n", "账本").unwrap();
    assert_eq!(std::fs::read(&ledger).unwrap(), b"one\ntwo\n");

    let victim = dir.join("victim.txt");
    let linked = dir.join("linked.txt");
    raw_write(&victim, b"ORIGINAL");
    std::fs::hard_link(&victim, &linked).unwrap();
    let err = append(&linked, b"EVIL\n", "账本").unwrap_err();
    assert!(err.contains("硬链接"), "{err}");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&dir).unwrap();
}
