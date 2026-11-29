//! 输出闸门测试：符号链接与目录目标都必须拒绝。

use super::reject_symlink;

#[test]
fn missing_path_is_allowed() {
    let path = std::env::temp_dir().join(format!("trit-guard-missing-{}", std::process::id()));
    let _ = std::fs::remove_file(&path);
    assert!(reject_symlink(&path).is_ok());
}

#[test]
fn directory_target_is_rejected() {
    let dir = std::env::temp_dir().join(format!("trit-guard-dir-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    assert!(reject_symlink(&dir).is_err());
    let _ = std::fs::remove_dir_all(&dir);
}

#[cfg(unix)]
#[test]
fn symlink_target_is_rejected() {
    use std::os::unix::fs::symlink;
    let dir = std::env::temp_dir().join(format!("trit-guard-link-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    let victim = dir.join("victim.txt");
    std::fs::write(&victim, "ORIGINAL").unwrap();
    let link = dir.join("out.png");
    symlink(&victim, &link).unwrap();
    assert!(reject_symlink(&link).is_err());
    assert_eq!(std::fs::read_to_string(&victim).unwrap(), "ORIGINAL");
    let _ = std::fs::remove_dir_all(&dir);
}
