//! 显式 `--witness` 后端：命中就报反例；网格撑得起就判完，撑不起老实说「判不了」。

use std::path::PathBuf;
use std::process::Command;

fn trit_bin() -> PathBuf {
    if let Ok(path) = std::env::var("CARGO_BIN_EXE_trit") {
        return PathBuf::from(path);
    }
    let mut dir = std::env::current_exe().expect("current exe");
    dir.pop();
    if dir.ends_with("deps") {
        dir.pop();
    }
    dir.join(format!("trit{}", std::env::consts::EXE_SUFFIX))
}

fn run(args: &[&str]) -> (String, String, i32) {
    let output = Command::new(trit_bin())
        .args(args)
        .output()
        .expect("failed to run trit binary");
    (
        String::from_utf8_lossy(&output.stdout).to_string(),
        String::from_utf8_lossy(&output.stderr).to_string(),
        output.status.code().unwrap_or(-1),
    )
}

/// 五变量的九次式要 `10^5` 点，默认预算 65536 装不下——这一档只能抽样，不许说证成。
const TOO_WIDE: &str = "(x+y+z+w+u)^9";

#[test]
fn explicit_witness_refutes_at_the_first_difference() {
    let (stdout, stderr, code) = run(&["prove", "--witness", "x^2", "x"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("后端：整数赋值"), "{stdout}");
}

#[test]
fn explicit_witness_reports_unknown_when_samples_agree() {
    // 恒等式，采样点当然全过；但网格撑不起来，不能因此说「证成」。
    let (stdout, stderr, code) = run(&["prove", "--witness", TOO_WIDE, TOO_WIDE]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("这些赋值点上两侧都相等"), "{stdout}");
    assert!(stdout.contains("抽样不等于证明"), "{stdout}");
    assert!(!stdout.contains("证成"), "抽样过了不等于证成：{stdout}");
}

#[test]
fn explicit_witness_json_marks_no_witness() {
    let (stdout, stderr, code) = run(&["prove", "--witness", "-f", "json", TOO_WIDE, TOO_WIDE]);
    assert_eq!(code, 1, "stderr={stderr}");
    let value: serde_json::Value = serde_json::from_str(&stdout).expect("stdout 是 JSON");
    assert_eq!(value["verdict"], serde_json::json!("unknown"), "{stdout}");
    let kind = &value["reason"]["kind"];
    assert_eq!(kind, &serde_json::json!("no-witness"), "{stdout}");
    assert_eq!(value["backend"], serde_json::json!("witness"), "{stdout}");
}
