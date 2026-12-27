//! `trit prove --normalize` 的集成测试：从判等走向化简。
//!
//! 覆盖单变量/多变量约分、互素保持、常数分数、证书签发与篡改拒绝、
//! 分母恒零、项数预算与 JSON 形状。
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
fn scratch(name: &str) -> PathBuf {
    PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name)
}
#[test]
fn normalize_cancels_univariate_factor() {
    let (stdout, stderr, code) = run(&["prove", "--normalize", "(x^2-1)/(x-1)"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("规范形：x + 1"), "{stdout}");
    assert!(stdout.contains("已化简为互素规范形"), "{stdout}");
    assert!(stdout.contains("x,…"), "{stdout}");
}
#[test]
fn normalize_cancels_multivariate_factor() {
    let (stdout, stderr, code) = run(&["prove", "--normalize", "(x^2-y^2)/(x-y)"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("规范形：x + y"), "{stdout}");
}
#[test]
fn normalize_keeps_coprime_fraction() {
    let (stdout, stderr, code) = run(&["prove", "--normalize", "(x+1)/(x+2)"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("规范形：(x + 1)/(x + 2)"), "{stdout}");
    assert!(stdout.contains("已是互素形式"), "{stdout}");
}
#[test]
fn normalize_cancels_integer_content_to_constant_fraction() {
    let (stdout, stderr, code) = run(&["prove", "--normalize", "(2*x+2)/(4*x+4)"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("规范形：1/2"), "{stdout}");
}
#[test]
fn normalize_certificate_roundtrips_and_rejects_tampering() {
    let cert = scratch("prove_normalize_cert.json");
    let _ = std::fs::remove_file(&cert);
    let (_, stderr, code) = run(&[
        "prove",
        "--normalize",
        "(x^3-1)/(x-1)",
        "--cert",
        cert.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "stderr={stderr}");

    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(
        stdout.contains("复核通过：normalize / simplified"),
        "{stdout}"
    );

    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: serde_json::Value = serde_json::from_str(&text).expect("证书是 JSON");
    value["certificate"]["numerator"] = serde_json::json!({"1,0,0": "9"});
    std::fs::write(&cert, serde_json::to_string_pretty(&value).expect("序列化")).expect("写回证书");

    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("不一致"), "{stderr}");
}
#[test]
fn normalize_zero_denominator_is_unknown() {
    let (stdout, stderr, code) = run(&["prove", "--normalize", "1/(x-x)"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("判不了"), "{stdout}");
    assert!(stdout.contains("分母恒为零"), "{stdout}");
}
#[test]
fn normalize_rejects_overflow_and_reports_difference() {
    let (stdout, _, code) = run(&["prove", "--normalize", "(x+1)^200"]);
    assert_eq!(code, 1, "{stdout}");
    assert!(
        stdout.contains("判不了") && stdout.contains("i128"),
        "{stdout}"
    );
    let (stdout, stderr, code) = run(&["prove", "--normalize", "x", "y"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("不等价"), "{stdout}");
}
#[test]
fn normalize_respects_term_budget() {
    let (stdout, stderr, code) = run(&["prove", "--normalize", "--max-terms", "1", "(x+1)^4"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("超过 --max-terms 1"), "{stdout}");
}
#[test]
fn normalize_json_carries_terms_and_certificate() {
    let (stdout, stderr, code) = run(&[
        "prove",
        "--normalize",
        "--format",
        "json",
        "(x^2-y^2)/(x-y)",
    ]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    let value: serde_json::Value = serde_json::from_str(&stdout).expect("JSON 输出");
    assert_eq!(value["backend"], "normalize");
    assert_eq!(value["verdict"], "simplified");
    assert_eq!(value["statement"]["rhs"], "x + y");
    assert_eq!(value["cancelled"], true);
    assert_eq!(value["certificate"]["kind"], "rational-normal-form");
    assert_eq!(value["numerator"]["1,0,0"], "1");
    assert_eq!(value["numerator"]["0,1,0"], "1");
    assert_eq!(value["denominator"]["0,0,0"], "1");
}
