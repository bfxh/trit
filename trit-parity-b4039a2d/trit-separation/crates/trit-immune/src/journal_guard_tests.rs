use super::*;
use std::io::Write as _;

/// 测试夹具必须绕过闸门造受害者/硬链接。
fn raw_write(path: &std::path::Path, body: &[u8]) {
    std::fs::OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .open(path)
        .unwrap()
        .write_all(body)
        .unwrap();
}

fn scratch(tag: &str) -> std::path::PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-journal-guard-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn hardlink_is_rejected() {
    let dir = scratch("hardlink");
    let victim = dir.join("victim");
    let linked = dir.join("repo.tritj");
    raw_write(&victim, b"ORIGINAL");
    std::fs::hard_link(&victim, &linked).unwrap();
    assert!(reject(&linked).is_err());
    assert!(reject(&dir.join("missing")).is_ok());
    assert_eq!(std::fs::read_to_string(&victim).unwrap(), "ORIGINAL");
    let _ = std::fs::remove_dir_all(&dir);
}

#[cfg(unix)]
#[test]
fn symlink_is_rejected() {
    use std::os::unix::fs::symlink;
    let dir = scratch("symlink");
    raw_write(&dir.join("victim"), b"ORIGINAL");
    symlink(dir.join("victim"), dir.join("repo.tritj")).unwrap();
    assert!(reject(&dir.join("repo.tritj")).is_err());
    assert!(reject(&dir.join("missing")).is_ok());
    let _ = std::fs::remove_dir_all(&dir);
}
