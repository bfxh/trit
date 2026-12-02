//! 输出硬链接拒绝（#999）：`reject_symlink` 也必须拦住共享 inode。

use super::reject_symlink;

#[test]
fn hardlink_target_is_rejected() {
    let dir = std::env::temp_dir().join(format!("trit-guard-hardlink-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    let victim = dir.join("victim.png");
    let out = dir.join("out.png");
    std::fs::write(&victim, b"ORIGINAL").unwrap();
    std::fs::hard_link(&victim, &out).unwrap();

    assert!(reject_symlink(&out).is_err());
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    let _ = std::fs::remove_dir_all(&dir);
}
