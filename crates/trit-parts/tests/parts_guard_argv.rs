//! `parts-guard` 缺值参数必须在解析阶段退出 2，而不是索引 panic。

use std::process::Command;

#[test]
fn missing_option_values_exit_two() {
    let exe = env!("CARGO_BIN_EXE_parts-guard");
    for args in [
        vec!["--status"],
        vec!["wait", "--status"],
        vec!["--log"],
        vec!["--registry"],
        vec!["--stall-sec"],
    ] {
        let out = Command::new(exe)
            .args(&args)
            .output()
            .expect("运行 parts-guard");
        assert_eq!(out.status.code(), Some(2), "args={args:?}");
        let stderr = String::from_utf8_lossy(&out.stderr);
        assert!(stderr.contains("缺少取值"), "args={args:?} stderr={stderr}");
    }
}
