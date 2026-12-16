//! gguf-to-mod 输出符号链接拒绝（#880）。

use std::path::PathBuf;
use trit_texture::output::reject_symlink;

fn scratch(name: &str) -> PathBuf {
    std::env::temp_dir().join(format!("trit-880-{}-{name}", std::process::id()))
}

#[cfg(unix)]
#[test]
fn symlink_target_is_rejected_and_victim_untouched() {
    let root = scratch("linked");
    let _ = std::fs::remove_dir_all(&root);
    std::fs::create_dir_all(&root).unwrap();
    let victim = root.join("victim.bin");
    std::fs::write(&victim, b"ORIGINAL").unwrap();
    let link = root.join("out.ttx");
    std::os::unix::fs::symlink(&victim, &link).unwrap();
    assert!(reject_symlink(&link).is_err());
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&root).unwrap();
}

#[test]
fn regular_or_missing_path_is_allowed() {
    let root = scratch("plain");
    let _ = std::fs::remove_dir_all(&root);
    std::fs::create_dir_all(&root).unwrap();
    let regular = root.join("plain.ttx");
    std::fs::write(&regular, b"data").unwrap();
    assert!(reject_symlink(&regular).is_ok());
    assert!(reject_symlink(&root.join("missing.ttx")).is_ok());
    std::fs::remove_dir_all(&root).unwrap();
}
