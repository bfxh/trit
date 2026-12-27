//! `trit prove --normalize LHS RHS` 的集成测试：双表达式规范化判等、反例与证书复核。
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
fn equivalence_reports_equal_with_cancellation() {
    let (stdout, stderr, code) = run(&["prove", "--normalize", "(x^2-1)/(x-1)", "x+1"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("左侧规范形：x + 1"), "{stdout}");
    assert!(stdout.contains("右侧规范形：x + 1"), "{stdout}");
    assert!(stdout.contains("判定：等价"), "{stdout}");
}

#[test]
fn equivalence_reports_difference_with_counterexample() {
    let (stdout, stderr, code) = run(&["prove", "--normalize", "x+1", "x+2"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("判定：不等价"), "{stdout}");
    assert!(stdout.contains("左 = 1，右 = 2"), "{stdout}");
}

#[test]
fn equivalence_respects_fixed_variable_slots() {
    let (stdout, stderr, code) = run(&["prove", "--normalize", "z+1", "y+1"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("左侧规范形：z + 1"), "{stdout}");
    assert!(stdout.contains("右侧规范形：y + 1"), "{stdout}");
    let (stdout, stderr, code) = run(&["prove", "--normalize", "z+1", "1+z"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("判定：等价"), "{stdout}");
}

#[test]
fn equivalence_finds_counterexample_beyond_small_grid() {
    let (stdout, stderr, code) = run(&["prove", "--normalize", "x*(x-1)*(x-2)", "0"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("x = 3"), "{stdout}");
    assert!(stdout.contains("左 = 6，右 = 0"), "{stdout}");
}

#[test]
fn equivalence_certificate_roundtrip_and_tampering() {
    let cert = scratch("prove_equiv_cert.json");
    let _ = std::fs::remove_file(&cert);
    let (_, stderr, code) = run(&[
        "prove",
        "--normalize",
        "(x^2-y^2)/(x-y)",
        "x+y",
        "--cert",
        cert.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "stderr={stderr}");
    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(
        stdout.contains("复核通过：normalize / equivalent"),
        "{stdout}"
    );
    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: serde_json::Value = serde_json::from_str(&text).expect("证书是 JSON");
    value["certificate"]["right_numerator"]["1,0,0"] = serde_json::json!("9");
    std::fs::write(&cert, serde_json::to_string_pretty(&value).expect("序列化")).expect("写回证书");
    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("不一致"), "{stderr}");
}

#[test]
fn equivalence_different_certificate_checks_counterexample() {
    let cert = scratch("prove_equiv_diff_cert.json");
    let _ = std::fs::remove_file(&cert);
    let (_, stderr, code) = run(&[
        "prove",
        "--normalize",
        "x+1",
        "x+2",
        "--cert",
        cert.to_str().unwrap(),
    ]);
    assert_eq!(code, 2, "stderr={stderr}");
    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(
        stdout.contains("复核通过：normalize / different"),
        "{stdout}"
    );
    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: serde_json::Value = serde_json::from_str(&text).expect("证书是 JSON");
    value["counterexample"]["lhs"] = serde_json::json!("999");
    std::fs::write(&cert, serde_json::to_string_pretty(&value).expect("序列化")).expect("写回证书");
    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("不一致"), "{stderr}");
}

#[test]
fn equivalence_json_carries_duplicate_fields_and_counterexample() {
    let (stdout, stderr, code) = run(&["prove", "--normalize", "--format", "json", "z+1", "y+1"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    let value: serde_json::Value = serde_json::from_str(&stdout).expect("JSON 输出");
    assert_eq!(value["backend"], "normalize");
    assert_eq!(value["verdict"], "different");
    assert_eq!(value["certificate"]["kind"], "rational-equivalence");
    assert_eq!(value["certificate"]["equal"], false);
    assert_eq!(value["left_numerator"]["0,0,1"], "1");
    assert_eq!(value["right_numerator"]["0,1,0"], "1");
    assert_eq!(
        value["certificate"]["left_numerator"],
        value["left_numerator"]
    );
    assert_eq!(
        value["certificate"]["right_numerator"],
        value["right_numerator"]
    );
    assert_eq!(value["counterexample"]["kind"], "integer-witness");
    assert_eq!(value["counterexample"]["lhs"], "2");
    assert_eq!(value["counterexample"]["rhs"], "1");
}

#[test]
fn equivalence_unknown_side_is_not_certified() {
    let (stdout, stderr, code) = run(&["prove", "--normalize", "1/(x-x)", "1"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("判不了"), "{stdout}");
    assert!(stdout.contains("分母恒为零"), "{stdout}");
    let (stdout, stderr, code) = run(&["prove", "--normalize", "--format", "json", "1", "1/(x-x)"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    let value: serde_json::Value = serde_json::from_str(&stdout).expect("JSON 输出");
    assert_eq!(value["verdict"], "unknown");
    assert_eq!(value["reason"]["kind"], "zero-denominator");
    assert!(value["certificate"].is_null());
}

#[test]
fn equivalence_respects_term_budget() {
    let (stdout, stderr, code) = run(&["prove", "--normalize", "--max-terms", "1", "(x+1)^4", "x"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("超过 --max-terms 1"), "{stdout}");
}
