//! journal 追加打开闸门：合法日志内容的硬链接/符号链接也不得被打开追加。

use std::fs;
use std::path::{Path, PathBuf};
use trit_immune::Journal;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-immune-append-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn valid_journal_bytes(dir: &Path) -> Vec<u8> {
    let path = dir.join("normal.tritj");
    drop(Journal::create(&path, "main").unwrap());
    fs::read(&path).unwrap()
}

#[test]
fn open_rejects_valid_hardlinked_journal() {
    let dir = scratch("hardlink");
    let bytes = valid_journal_bytes(&dir);
    let victim = dir.join("victim.tritj");
    fs::write(&victim, &bytes).unwrap();
    let linked = dir.join("linked.tritj");
    fs::hard_link(&victim, &linked).unwrap();

    assert!(
        Journal::open(&linked).is_err(),
        "有效内容的硬链接日志也必须拒绝"
    );
    assert_eq!(fs::read(&victim).unwrap(), bytes);
    let _ = fs::remove_dir_all(&dir);
}

#[cfg(unix)]
#[test]
fn open_rejects_valid_symlinked_journal() {
    use std::os::unix::fs::symlink;

    let dir = scratch("symlink");
    let bytes = valid_journal_bytes(&dir);
    let victim = dir.join("victim.tritj");
    fs::write(&victim, &bytes).unwrap();
    let linked = dir.join("linked.tritj");
    symlink(&victim, &linked).unwrap();

    assert!(
        Journal::open(&linked).is_err(),
        "有效内容的符号链接日志也必须拒绝"
    );
    assert_eq!(fs::read(&victim).unwrap(), bytes);
    let _ = fs::remove_dir_all(&dir);
}
