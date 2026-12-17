//! `parts-guard` 的 `--registry` / `--log` 写盘目标不得是硬链接（避免写穿受害者）。

use std::fs;
use std::process::{Command, Output};

fn scratch(tag: &str) -> std::path::PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-guard-out-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn run_guard(args: &[&str]) -> Output {
    let mut cmd = Command::new(env!("CARGO_BIN_EXE_parts-guard"));
    cmd.args(args);
    cmd.args([
        "--poll-sec",
        "1",
        "--stall-sec",
        "10",
        "--disk-min-gb",
        "0",
        "--",
    ]);
    #[cfg(windows)]
    cmd.args(["cmd", "/C", "echo hello"]);
    #[cfg(unix)]
    cmd.args(["sh", "-c", "echo hello"]);
    cmd.output().unwrap()
}

#[test]
fn registry_hardlink_is_not_followed() {
    let dir = scratch("registry");
    let victim = dir.join("victim.md");
    let registry = dir.join("RUNS.md");
    fs::write(&victim, "ORIGINAL-VICTIM-CONTENT").unwrap();
    fs::hard_link(&victim, &registry).unwrap();

    let out = run_guard(&["--registry", registry.to_str().unwrap(), "--retries", "0"]);
    assert!(
        out.status.success(),
        "{}",
        String::from_utf8_lossy(&out.stderr)
    );
    assert_eq!(
        fs::read_to_string(&victim).unwrap(),
        "ORIGINAL-VICTIM-CONTENT",
        "硬链接登记表不得写穿受害者"
    );
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn log_hardlink_is_not_followed() {
    let dir = scratch("log");
    let victim = dir.join("victim.log");
    let log = dir.join("train.log");
    fs::write(&victim, "ORIGINAL-VICTIM-CONTENT").unwrap();
    fs::hard_link(&victim, &log).unwrap();

    let out = run_guard(&["--log", log.to_str().unwrap(), "--retries", "0"]);
    assert!(
        out.status.success(),
        "{}",
        String::from_utf8_lossy(&out.stderr)
    );
    assert_eq!(
        fs::read_to_string(&victim).unwrap(),
        "ORIGINAL-VICTIM-CONTENT",
        "硬链接日志不得写穿受害者"
    );
    let _ = fs::remove_dir_all(&dir);
}
