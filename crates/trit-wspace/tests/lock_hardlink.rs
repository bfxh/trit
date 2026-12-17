//! 锁路径硬链接反向证明：不能截断共享 inode 的受害者文件。

mod common;

use common::{fixture, patch_run, temp_dir};

/// 锁路径被换成硬链接时，获取锁前必须拒绝，不能截断共享 inode 的受害者文件。
#[test]
fn hardlink_lock_path_is_rejected_without_touching_victim() {
    let dir = temp_dir("hardlink-lock");
    let (source, patch) = fixture(&dir);
    let out = dir.join("edited.wsp");
    let victim = dir.join("victim.txt");
    std::fs::write(&victim, b"ORIGINAL").unwrap();
    std::fs::hard_link(&victim, dir.join("edited.wsp.lock")).unwrap();

    let output = patch_run(&source, &patch, &out, None, "100");
    assert!(!output.status.success(), "硬链接锁路径必须拒绝");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    assert!(!out.exists());
}
