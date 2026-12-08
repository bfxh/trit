//! `trit prove` 的集成测试：跑真实二进制，验证退出码、输出与证书往返。反证优先：
//! 每条「证成」都配一条同形状的「证伪」，否则测的只是打印格式。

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
    let dir = PathBuf::from(env!("CARGO_TARGET_TMPDIR"));
    dir.join(name)
}

#[test]
fn gf3_identity_is_proven_with_exit_zero() {
    let (stdout, stderr, code) = run(&["prove", "--gf3", "(x+1)^2", "x^2+2*x+1"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("证成"), "{stdout}");
    assert!(stdout.contains("自检通过"), "{stdout}");
}

#[test]
fn gf3_false_identity_is_refuted_with_exit_two() {
    let (stdout, stderr, code) = run(&["prove", "--gf3", "x^2+1", "x^2+2"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("证伪"), "{stdout}");
    assert!(stdout.contains("反例"), "{stdout}");
}

#[test]
fn gf2_constant_xor_matches_aes_field() {
    // 0x57 ⊕ 0x83 = 0xD4：这是加法（XOR），不是整数加法。
    let (stdout, stderr, code) = run(&["prove", "--gf2", "0x57+0x83", "0xD4"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("GF(2^8)"), "{stdout}");
    assert!(stdout.contains("0x11B"), "{stdout}");
}

#[test]
fn gf2_integer_addition_is_refuted() {
    // 同一对数的整数和 0xDA 在 GF(2^8) 里不成立：反例就是这两个常数。
    let (stdout, stderr, code) = run(&["prove", "--gf2", "0x57+0x83", "0xDA"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("0xD4"), "{stdout}");
    assert!(stdout.contains("0xDA"), "{stdout}");
}

#[test]
fn frobenius_identity_needs_no_expansion() {
    let (stdout, stderr, code) = run(&["prove", "--gf2", "(x+1)^128", "x^128+1"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("129 个"), "应使用 129 个线性模数：{stdout}");
    assert!(stdout.contains("自检通过"), "{stdout}");
}

#[test]
fn certificate_roundtrips_through_check() {
    let cert = scratch("prove_roundtrip.json");
    let _ = std::fs::remove_file(&cert);
    let (_, stderr, code) = run(&[
        "prove",
        "--gf3",
        "(x+1)^3",
        "(x+1)*(x+1)*(x+1)",
        "--cert",
        cert.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "stderr={stderr}");
    assert!(cert.exists(), "证书没写出来");

    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("复核通过：gf3 / proven"), "{stdout}");
}

#[test]
fn tampered_certificate_is_rejected() {
    let cert = scratch("prove_tampered.json");
    let _ = std::fs::remove_file(&cert);
    let (_, stderr, code) = run(&[
        "prove",
        "--gf2",
        "(x+0x57)*(x+0x83)",
        "x^2+0xD4*x+0xC1",
        "--cert",
        cert.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "stderr={stderr}");

    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: serde_json::Value = serde_json::from_str(&text).expect("证书是 JSON");
    value["certificate"]["lhs_res"][0] = serde_json::json!([9]);
    std::fs::write(&cert, serde_json::to_string_pretty(&value).expect("序列化")).expect("写回证书");

    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("复核失败"), "{stderr}");
}

#[test]
fn insufficient_budget_reports_unknown() {
    let (stdout, stderr, code) = run(&["prove", "--gf2", "--budget", "2", "(x+1)^128", "x^128+1"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("判不了"), "{stdout}");
    assert!(
        stdout.contains("--budget 129"),
        "应提示怎么提高预算：{stdout}"
    );
}

#[test]
fn syntax_error_is_exit_one() {
    let (_, stderr, code) = run(&["prove", "x+", "x"]);
    assert_eq!(code, 1, "stderr={stderr}");
    assert!(stderr.contains("表达式意外结束"), "{stderr}");
}

#[test]
fn composite_modulus_is_rejected() {
    // 0x101 = x^8 + 1 = (x+1)^8，在 GF(2) 上可约，乘法会没有逆元。
    let (_, stderr, code) = run(&["prove", "--gf2", "--modulus", "0x101", "x", "x"]);
    assert_eq!(code, 1, "stderr={stderr}");
    assert!(stderr.contains("可约"), "{stderr}");
}
