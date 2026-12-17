//! 跨平台硬链接反向证明：`--write` 发现文件需要格式化时不能写穿共享 inode。

use std::process::Command;

#[test]
fn write_refuses_hardlink_input() {
    let dir = std::env::temp_dir().join(format!("trit-fmt-hardlink-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    let victim = dir.join("victim.json");
    let linked = dir.join("linked.json");
    std::fs::write(&victim, "{\"a\":1}").unwrap();
    std::fs::hard_link(&victim, &linked).unwrap();

    let out = Command::new(env!("CARGO_BIN_EXE_trit-fmt"))
        .args(["--write", linked.to_str().unwrap()])
        .output()
        .unwrap();
    assert!(!out.status.success(), "硬链接输入必须拒绝: {out:?}");
    assert_eq!(std::fs::read_to_string(&victim).unwrap(), "{\"a\":1}");
    let _ = std::fs::remove_dir_all(&dir);
}
