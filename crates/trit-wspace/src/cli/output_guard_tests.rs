use super::*;
use std::io::Write as _;
use std::path::PathBuf;

/// 测试夹具必须绕过闸门造受害者/硬链接。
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
    let dir = std::env::temp_dir().join(format!("trit-wspace-guard-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn write_refuses_hardlink_and_keeps_victim() {
    let dir = scratch("hardlink");
    let victim = dir.join("victim.txt");
    let out = dir.join("out.txt");
    raw_write(&victim, b"ORIGINAL");
    std::fs::hard_link(&victim, &out).unwrap();
    assert!(write_text(&out, "REPLACED").is_err());
    assert!(write_bytes(&out, b"REPLACED").is_err());
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&dir).unwrap();
}

#[cfg(unix)]
#[test]
fn output_dir_symlink_is_rejected() {
    let dir = scratch("symlink-dir");
    let outside = dir.join("outside");
    std::fs::create_dir_all(&outside).unwrap();
    let link = dir.join("link");
    std::os::unix::fs::symlink(&outside, &link).unwrap();
    assert!(ensure_dir(&link).is_err());
    assert!(!outside.join("sub").exists());
    std::fs::remove_dir_all(&dir).unwrap();
}
