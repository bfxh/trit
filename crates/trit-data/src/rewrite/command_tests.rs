//! 外部命令重写器的用例：argv 拆分、stdin→stdout、超时 fail-closed。

use super::command::{CommandRewriter, run_command, split_command};
use std::time::Duration;

#[test]
fn split_command_keeps_quoted_spaces() {
    assert_eq!(
        split_command("srv --style formal").unwrap(),
        vec!["srv", "--style", "formal"]
    );
    assert_eq!(
        split_command(r#"pwsh -NoProfile -Command "Write-Output 'a b'""#).unwrap(),
        vec!["pwsh", "-NoProfile", "-Command", "Write-Output 'a b'"]
    );
    assert!(split_command("").unwrap_err().contains("命令为空"));
    assert!(split_command(r#"srv "unterminated"#).is_err());
    // 空引号也算一个参数，不能被空白吃掉
    assert_eq!(split_command(r#"srv """#).unwrap(), vec!["srv", ""]);
}

/// 平台各取一个「把 stdin 原样吐到 stdout」的最小命令。
fn echo_argv() -> (String, Vec<String>) {
    if cfg!(windows) {
        (
            "powershell".into(),
            vec![
                "-NoProfile".into(),
                "-Command".into(),
                "[Console]::In.ReadToEnd()".into(),
            ],
        )
    } else {
        ("sh".into(), vec!["-c".into(), "cat".into()])
    }
}

/// 「睡过头」的命令，用来量超时分支。
fn sleep_argv() -> (String, Vec<String>) {
    if cfg!(windows) {
        (
            "powershell".into(),
            vec![
                "-NoProfile".into(),
                "-Command".into(),
                "Start-Sleep -Seconds 5".into(),
            ],
        )
    } else {
        ("sh".into(), vec!["-c".into(), "sleep 5".into()])
    }
}

/// 往 stdout 直写一个非法 UTF-8 字节（0xFF），绕开任何码页转码。
fn garbage_argv() -> (String, Vec<String>) {
    if cfg!(windows) {
        (
            "powershell".into(),
            vec![
                "-NoProfile".into(),
                "-Command".into(),
                "[Console]::OpenStandardOutput().Write([byte[]](255), 0, 1)".into(),
            ],
        )
    } else {
        ("sh".into(), vec!["-c".into(), "printf '\\377'".into()])
    }
}

/// 什么都不往 stdout 写的命令，用来钉住 `empty` 与 `not-utf8` 的分界。
fn silent_argv() -> (String, Vec<String>) {
    if cfg!(windows) {
        (
            "powershell".into(),
            vec!["-NoProfile".into(), "-Command".into(), "exit 0".into()],
        )
    } else {
        ("sh".into(), vec!["-c".into(), "cat >/dev/null".into()])
    }
}

#[test]
fn command_rewriter_pipes_stdin_to_stdout() {
    let (prog, args) = echo_argv();
    let out = run_command(
        &prog,
        &args,
        "pytest -q got 42 passed",
        Duration::from_secs(20),
    )
    .unwrap();
    assert_eq!(out, "pytest -q got 42 passed");
}

#[test]
fn command_rewriter_reports_non_utf8_stdout_as_not_utf8() {
    let (prog, args) = garbage_argv();
    let err = run_command(&prog, &args, "x", Duration::from_secs(20)).unwrap_err();
    // 曾经这里报的是 `empty: 重写器没有输出`——明明有字节，只是不是 UTF-8。
    assert!(err.starts_with("not-utf8:"), "{err}");
}

#[test]
fn command_rewriter_keeps_empty_for_a_truly_quiet_child() {
    let (prog, args) = silent_argv();
    let err = run_command(&prog, &args, "x", Duration::from_secs(20)).unwrap_err();
    assert!(err.starts_with("empty:"), "{err}");
}

#[test]
fn command_rewriter_fails_closed_on_timeout() {
    let (prog, args) = sleep_argv();
    let err = run_command(&prog, &args, "x", Duration::from_millis(300)).unwrap_err();
    assert!(err.starts_with("timeout:"), "{err}");
    assert!(CommandRewriter::parse("  ", Duration::from_secs(5)).is_err());
    assert!(CommandRewriter::parse("srv", Duration::from_secs(0)).is_err());
}

/// 非 0 退出 + 往 stderr 直写一个非法 UTF-8 字节：失败信息要留下字节数，不能整段消失。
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

/// 非 0 退出 + 正常 UTF-8 stderr：这段文字必须原样进失败信息。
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
