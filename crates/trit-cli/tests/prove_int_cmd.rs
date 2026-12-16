//! `trit prove --int` 的集成测试：`Z[x]` 后端。
//!
//! 与 `prove_cmd.rs` 分开的原因：那一份已经贴着模块预算的 146 行上限，
//! 而 Z 后端的语义（整数恒等、溢出、系数级反例）值得单独一组用例。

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
fn int_identity_is_proven_over_z() {
    let (stdout, stderr, code) = run(&["prove", "--int", "(x+1)^2", "x^2+2*x+1"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("Z[x]"), "{stdout}");
    assert!(stdout.contains("x^2 + 2*x + 1"), "{stdout}");
}

#[test]
fn int_keeps_negative_coefficients() {
    // (x - 1)^2 = x^2 - 2x + 1：有限域后端会把 -2 归一成别的元素，Z 上原样保留。
    let (stdout, stderr, code) = run(&["prove", "--int", "(x-1)^2", "x^2-2*x+1"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("x^2 - 2*x + 1"), "{stdout}");
}

#[test]
fn int_refutes_what_gf2_accepts() {
    // 同一个式子：GF(2) 上是 Frobenius 恒等，Z 上 x^1 的系数是 128。
    // 这是三个后端语义不同的最小证据。
    let (stdout, stderr, code) = run(&["prove", "--int", "(x+1)^128", "x^128+1"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("证伪"), "{stdout}");
    assert!(stdout.contains("x 项的系数"), "{stdout}");
    assert!(stdout.contains("128"), "{stdout}");
}

#[test]
fn int_overflow_reports_unknown_not_a_guess() {
    let (stdout, stderr, code) = run(&["prove", "--int", "(x+1)^200", "x"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("判不了"), "{stdout}");
    assert!(stdout.contains("i128"), "{stdout}");
    assert!(stdout.contains("--mod-n"), "应提示可换更弱的后端：{stdout}");
}

#[test]
fn int_certificate_roundtrips_and_rejects_tampering() {
    let cert = scratch("prove_int_cert.json");
    let _ = std::fs::remove_file(&cert);
    let (_, stderr, code) = run(&[
        "prove",
        "--int",
        "(x+1)^4",
        "(x^2+2*x+1)^2",
        "--cert",
        cert.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "stderr={stderr}");

    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("复核通过：z / proven"), "{stdout}");

    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: serde_json::Value = serde_json::from_str(&text).expect("证书是 JSON");
    // 把 x^2 项的系数 6 改成 7：重算得到 6，必须对不上。
    value["certificate"]["lhs"]["2,0,0"] = serde_json::json!("7");
    std::fs::write(&cert, serde_json::to_string_pretty(&value).expect("序列化")).expect("写回证书");

    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("不一致"), "{stderr}");
}
