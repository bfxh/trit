//! 显式 `--witness` 后端：命中就报反例；网格撑得起就判完，撑不起老实说「判不了」。

#[path = "support/bin.rs"]
mod bin;

/// 五变量的九次式要 `10^5` 点，默认预算 65536 装不下——异式只能抽样，不许说证成。
const TOO_WIDE: &str = "(x+y+z+w+u)^9";

/// 同一个式子的重排：结构不同，所以省不掉网格，真要走 `10^5` 点。
const TOO_WIDE_REORDERED: &str = "(w+z+y+x+u)^9";

#[test]
fn explicit_witness_refutes_at_the_first_difference() {
    let (stdout, stderr, code) = bin::run(&["prove", "--witness", "x^2", "x"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("后端：整数赋值"), "{stdout}");
}

#[test]
fn explicit_witness_reports_unknown_when_samples_agree() {
    // 恒等式的两种写法，采样点当然全过；但网格撑不起来，不能因此说「证成」。
    let (stdout, stderr, code) = bin::run(&["prove", "--witness", TOO_WIDE, TOO_WIDE_REORDERED]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("这些赋值点上两侧都相等"), "{stdout}");
    assert!(stdout.contains("抽样不等于证明"), "{stdout}");
    assert!(!stdout.contains("证成"), "抽样过了不等于证成：{stdout}");
}

#[test]
fn explicit_witness_json_marks_no_witness() {
    let args = [
        "prove",
        "--witness",
        "-f",
        "json",
        TOO_WIDE,
        TOO_WIDE_REORDERED,
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 1, "stderr={stderr}");
    let value: serde_json::Value = serde_json::from_str(&stdout).expect("stdout 是 JSON");
    assert_eq!(value["verdict"], serde_json::json!("unknown"), "{stdout}");
    let kind = &value["reason"]["kind"];
    assert_eq!(kind, &serde_json::json!("no-witness"), "{stdout}");
    assert_eq!(value["backend"], serde_json::json!("witness"), "{stdout}");
}
