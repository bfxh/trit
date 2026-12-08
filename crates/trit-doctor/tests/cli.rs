//! 宿主入口的冒烟测试：`--help` 打印用法、未知参数走 2。

use std::process::Command;

#[test]
fn help_prints_usage() {
    let exe = env!("CARGO_BIN_EXE_trit-doctor");
    let output = Command::new(exe).arg("--help").output().unwrap();
    assert!(output.status.success());
    let text = String::from_utf8_lossy(&output.stdout);
    assert!(text.contains("usage: trit-doctor"), "stdout={text}");
}

#[test]
fn unknown_argument_is_rejected() {
    let exe = env!("CARGO_BIN_EXE_trit-doctor");
    let output = Command::new(exe).arg("--nope").output().unwrap();
    assert_eq!(output.status.code(), Some(2));
    let text = String::from_utf8_lossy(&output.stdout);
    assert!(text.contains("unrecognized argument: --nope"));
}
