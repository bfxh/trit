//! `trit-fmt --write` 不得穿透硬链接改写共享 inode 的受害文件。

use std::process::Command;

#[test]
fn write_refuses_hardlink_input() {
    let dir = std::env::temp_dir().join(format!("trit-fmt-hardlink-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    let victim = dir.join("victim.json");
    let link = dir.join("out.json");
    let original = "{\"a\":1}";
    std::fs::write(&victim, original).unwrap();
    std::fs::hard_link(&victim, &link).unwrap();

    let out = Command::new(env!("CARGO_BIN_EXE_trit-fmt"))
        .args(["--write", link.to_str().unwrap()])
        .output()
        .unwrap();
    assert!(!out.status.success());
    assert_eq!(std::fs::read_to_string(&victim).unwrap(), original);
    assert_eq!(std::fs::read_to_string(&link).unwrap(), original);
    let _ = std::fs::remove_dir_all(&dir);
}
