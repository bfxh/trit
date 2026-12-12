//! stderr 侧的用例：非 0 退出时诊断文本不能被静默吞掉。

use super::command_run::run_command;
use std::time::Duration;

/// 非 0 退出 + 往 stderr 直写一个非法 UTF-8 字节（0xFF），绕开任何码页转码。
fn bad_stderr_argv() -> (String, Vec<String>) {
    if cfg!(windows) {
        (
            "powershell".into(),
            vec![
                "-NoProfile".into(),
                "-Command".into(),
                "[Console]::OpenStandardError().Write([byte[]](255), 0, 1); exit 3".into(),
            ],
        )
    } else {
        ("sh".into(), vec!["-c".into(), "printf '\\377' 1>&2; exit 3".into()])
    }
}

/// 非 0 退出 + 正常 UTF-8 stderr。
fn noisy_stderr_argv() -> (String, Vec<String>) {
    if cfg!(windows) {
        (
            "powershell".into(),
            vec![
                "-NoProfile".into(),
                "-Command".into(),
                "[Console]::Error.WriteLine('boom'); exit 3".into(),
            ],
        )
    } else {
        ("sh".into(), vec!["-c".into(), "echo boom 1>&2; exit 3".into()])
    }
}

#[test]
fn command_rewriter_surfaces_utf8_stderr_on_nonzero_exit() {
    let (prog, args) = noisy_stderr_argv();
    let err = run_command(&prog, &args, "x", Duration::from_secs(20)).unwrap_err();
    assert!(err.starts_with("exit: 3"), "{err}");
    assert!(err.contains("boom"), "stderr 文本丢了：{err}");
}

#[test]
fn command_rewriter_keeps_byte_count_for_non_utf8_stderr() {
    let (prog, args) = bad_stderr_argv();
    let err = run_command(&prog, &args, "x", Duration::from_secs(20)).unwrap_err();
    // 曾经这里走 read_to_string，出错时整段 stderr 变成空串，只剩 `exit: 3`。
    assert!(err.starts_with("exit: 3"), "{err}");
    assert!(err.contains("非 UTF-8 stderr 1 字节"), "{err}");
}
