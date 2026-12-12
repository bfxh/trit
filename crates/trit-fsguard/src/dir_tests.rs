//! `dir` 回归（#998/#996）：祖先链接必须拒绝，普通路径不受影响。

use super::{check_dir, ensure_dir};
use std::path::PathBuf;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-fsguard-dir-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn nested_directories_are_created() {
    let dir = scratch("nested");
    let out = dir.join("a").join("b");
    ensure_dir(&out, "输出目录").unwrap();
    assert!(out.is_dir());
    std::fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn check_dir_does_not_create() {
    let dir = scratch("check");
    let out = dir.join("a").join("b");
    check_dir(&out, "输出目录").unwrap();
    assert!(!out.exists());
    std::fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn file_target_is_rejected() {
    let dir = scratch("file");
    let file = dir.join("plain.bin");
    std::fs::write(&file, b"x").unwrap();
    assert!(ensure_dir(&file, "输出目录").is_err());
    assert!(check_dir(&file, "输出目录").is_err());
    std::fs::remove_dir_all(&dir).unwrap();
}

#[cfg(unix)]
#[test]
fn symlink_ancestor_is_rejected_without_creating_target() {
    let dir = scratch("symlink");
    let outside = dir.join("outside");
    std::fs::create_dir_all(&outside).unwrap();
    let link = dir.join("link");
    std::os::unix::fs::symlink(&outside, &link).unwrap();

    let out = link.join("sub");
    assert!(check_dir(&out, "输出目录").is_err());
    assert!(ensure_dir(&out, "输出目录").is_err());
    assert!(!outside.join("sub").exists());
    std::fs::remove_dir_all(&dir).unwrap();
}
