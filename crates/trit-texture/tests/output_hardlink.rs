//! 输出硬链接拒绝（#999）：写入前必须识别共享 inode，受害者不能被截断。

use std::path::PathBuf;
use trit_texture::output::reject_symlink;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-999-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn hardlink_target_is_rejected_and_victim_untouched() {
    let root = scratch("hardlink");
    let victim = root.join("victim.bin");
    let out = root.join("out.ttx");
    std::fs::write(&victim, b"ORIGINAL").unwrap();
    std::fs::hard_link(&victim, &out).unwrap();

    assert!(reject_symlink(&out).is_err());
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&root).unwrap();
}
