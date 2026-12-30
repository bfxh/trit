//! `parts-guard --status` 不得跟随符号链接覆盖外部文件。

#[cfg(unix)]
#[test]
fn status_symlink_is_not_followed() {
    use std::os::unix::fs::symlink;
    use std::process::Command;

    let dir = std::env::temp_dir().join(format!("trit-guard-symlink-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    let victim = dir.join("victim.txt");
    std::fs::write(&victim, "ORIGINAL-VICTIM-CONTENT").unwrap();
    let status = dir.join("status.json");
    symlink(&victim, &status).unwrap();

    let out = Command::new(env!("CARGO_BIN_EXE_parts-guard"))
        .args([
            "--status",
            status.to_str().unwrap(),
            "--poll-sec",
            "1",
            "--stall-sec",
            "10",
            "--retries",
            "0",
            "--disk-min-gb",
            "0",
            "--",
            "sh",
            "-c",
            "exit 0",
        ])
        .output()
        .unwrap();
    assert!(
        out.status.success(),
        "{}",
        String::from_utf8_lossy(&out.stderr)
    );
    assert_eq!(
        std::fs::read_to_string(&victim).unwrap(),
        "ORIGINAL-VICTIM-CONTENT"
    );
    assert!(
        std::fs::symlink_metadata(&status)
            .unwrap()
            .file_type()
            .is_symlink()
    );
    let _ = std::fs::remove_dir_all(&dir);
}
