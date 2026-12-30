//! `trit-fmt --write` 不得跟随输入符号链接改写外部文件。

#[cfg(unix)]
#[test]
fn write_refuses_symlink_input() {
    use std::os::unix::fs::symlink;
    use std::process::Command;

    let dir = std::env::temp_dir().join(format!("trit-fmt-symlink-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    let victim = dir.join("victim.txt");
    std::fs::write(&victim, "{\"a\":1}").unwrap();
    let link = dir.join("bad.json");
    symlink(&victim, &link).unwrap();

    let out = Command::new(env!("CARGO_BIN_EXE_trit-fmt"))
        .args(["--write", link.to_str().unwrap()])
        .output()
        .unwrap();
    assert!(!out.status.success());
    assert_eq!(std::fs::read_to_string(&victim).unwrap(), "{\"a\":1}");
    assert!(
        std::fs::symlink_metadata(&link)
            .unwrap()
            .file_type()
            .is_symlink()
    );
    let _ = std::fs::remove_dir_all(&dir);
}
