//! `parts-guard --status` 目标是硬链接时也不得写穿（#1137）。
//!
//! 原有 `guard_status_symlink.rs` 只覆盖符号链接且 `cfg(unix)`；硬链接在 Windows 普通
//! 用户下也能建，所以这条在两边都真跑：写状态走 `trit_fsguard::save::write` 后必须
//! 拒绝并保持受害者原样。

use std::fs;
use std::process::Command;

#[test]
fn status_hardlink_is_not_followed() {
    let dir = std::env::temp_dir().join(format!("trit-guard-hlink-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    let victim = dir.join("victim.json");
    fs::write(&victim, "ORIGINAL-VICTIM-CONTENT").unwrap();
    let status = dir.join("status.json");
    fs::hard_link(&victim, &status).unwrap();

    let mut cmd = Command::new(env!("CARGO_BIN_EXE_parts-guard"));
    cmd.args([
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
    ]);
    #[cfg(windows)]
    cmd.args(["cmd", "/c", "exit 0"]);
    #[cfg(unix)]
    cmd.args(["sh", "-c", "exit 0"]);

    let out = cmd.output().unwrap();
    assert!(
        out.status.success(),
        "{}",
        String::from_utf8_lossy(&out.stderr)
    );
    assert_eq!(
        fs::read_to_string(&victim).unwrap(),
        "ORIGINAL-VICTIM-CONTENT",
        "硬链接目标不得被写"
    );
    let meta = fs::symlink_metadata(&status).unwrap();
    assert!(!meta.is_dir(), "状态路径应保持为链接本身");
    let _ = fs::remove_dir_all(&dir);
}
