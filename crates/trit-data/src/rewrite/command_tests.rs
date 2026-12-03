//! 外部命令重写器的用例：argv 拆分、stdin→stdout、超时 fail-closed。

use super::command::split_command;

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
