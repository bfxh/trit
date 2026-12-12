//! `trit prove --int` 的有理式集成测试：除法、交叉相乘、分母为零的拒绝。
//!
//! 单变量与多变量的多项式用例在 `prove_int_cmd.rs` / `prove_multi_cmd.rs`；
//! 这一份只管「`/` 进来以后发生了什么」。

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
fn division_that_cancels_is_proven() {
    // (x^2-1)/(x-1) = x+1：分子能整除分母，但判定不依赖这一点——
    // 交叉相乘 (x^2-1)*1 与 (x+1)*(x-1) 逐项相等。
    let (stdout, stderr, code) = run(&["prove", "--int", "(x^2-1)/(x-1)", "x+1"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("有理式（交叉相乘）"), "{stdout}");
    assert!(stdout.contains("交叉相乘后"), "{stdout}");
}

#[test]
fn sums_of_fractions_are_proven() {
    // 1/x + 1/y = (x+y)/(x*y)，两侧通分后是同一张表。
    let (stdout, stderr, code) = run(&["prove", "--int", "1/x+1/y", "(x+y)/(x*y)"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("Z[x,y]"), "{stdout}");
}

#[test]
fn zero_denominator_is_rejected_not_proven() {
    // 1/(x-x) 的分母恒为零。若不先拦，交叉相乘两边都是零，任何式子都会被「证成」。
    let (stdout, stderr, code) = run(&["prove", "--int", "1/(x-x)", "1"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("分母恒为零"), "{stderr}");
}

#[test]
fn rational_mismatch_is_refuted() {
    let (stdout, stderr, code) = run(&["prove", "--int", "(x^2-1)/(x-1)", "x-1"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("证伪"), "{stdout}");
    assert!(stdout.contains("项的系数"), "{stdout}");
}

#[test]
fn rational_certificate_roundtrips() {
    let cert = scratch("prove_rat_cert.json");
    let _ = std::fs::remove_file(&cert);
    let (_, stderr, code) = run(&[
        "prove",
        "--int",
        "(x^2-1)/(x-1)",
        "x+1",
        "--cert",
        cert.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "stderr={stderr}");

    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("复核通过：z / proven"), "{stdout}");
}

#[test]
fn finite_field_backends_reject_division() {
    // 除法只在 Z 上归约；有限域后端明说而不是悄悄按「乘以逆元」处理。
    let (stdout, stderr, code) = run(&["prove", "--gf3", "(x+1)/x", "1+1/x"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("不支持除法"), "{stderr}");
    assert!(stderr.contains("--int"), "{stderr}");
}
