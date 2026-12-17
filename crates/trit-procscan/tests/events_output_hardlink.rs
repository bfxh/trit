//! `trit-procscan run --events` 输出硬链接拒绝：不能截断包外共享 inode。

use std::path::PathBuf;
use std::process::Command;

fn scratch(tag: &str) -> PathBuf {
    let dir =
        std::env::temp_dir().join(format!("trit-procscan-hlink-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn hardlink_events_output_is_rejected_and_victim_untouched() {
    let dir = scratch("events");
    let victim = dir.join("victim.jsonl");
    let out = dir.join("events.jsonl");
    std::fs::write(&victim, b"ORIGINAL").unwrap();
    std::fs::hard_link(&victim, &out).unwrap();

    let output = Command::new(env!("CARGO_BIN_EXE_trit-procscan"))
        .arg("run")
        .arg("--interval-ms")
        .arg("100")
        .arg("--events")
        .arg(&out)
        .arg("--")
        .arg(env!("CARGO_BIN_EXE_trit-procscan"))
        .arg("--help")
        .output()
        .unwrap();

    assert!(
        !output.status.success(),
        "硬链接事件输出必须拒绝: {output:?}"
    );
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&dir).unwrap();
}
