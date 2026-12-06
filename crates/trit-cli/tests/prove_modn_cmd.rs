//! `trit prove --mod-n` 的集成测试：`Z/nZ[x,y,z]` 后端。
//!
//! 这一份的重点是「定位」：它比 `--int` 弱（模 n 相等不等于整数恒等），但比
//! `--int` 能判得多（每步取模，不溢出）。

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

#[test]
fn binomial_expansion_is_proven_mod_5() {
    let (stdout, stderr, code) = run(&["prove", "--mod-n", "5", "(x+1)^2", "x^2+2*x+1"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("Z/5Z[x]"), "{stdout}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
}

#[test]
fn frobenius_holds_mod_2() {
    // 同一个式子在 Z/2Z 上成立、在 Z/3Z 上不成立：这是「模数决定结论」的最小对照。
    let (stdout, stderr, code) = run(&["prove", "--mod-n", "2", "(x+1)^2", "x^2+1"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("Z/2Z[x]"), "{stdout}");
}

#[test]
fn frobenius_fails_mod_3() {
    let (stdout, stderr, code) = run(&["prove", "--mod-n", "3", "(x+1)^2", "x^2+1"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("证伪"), "{stdout}");
    assert!(stdout.contains("整数上一定不等"), "{stdout}");
}

#[test]
fn large_exponent_does_not_overflow() {
    // (x+1)^1000 在 --int 上必然溢出；模 65537 每步取模，展开 1001 项。
    let (stdout, stderr, code) = run(&["prove", "--mod-n", "65537", "(x+1)^1000", "(x+1)^1000"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("1001 项"), "{stdout}");
}

#[test]
fn bad_modulus_is_rejected() {
    let (stdout, stderr, code) = run(&["prove", "--mod-n", "1", "x", "x"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("模数必须 ≥ 2"), "{stdout}");
}

#[test]
fn division_is_rejected() {
    let (stdout, stderr, code) = run(&["prove", "--mod-n", "5", "1/x", "x"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("不支持除法"), "{stderr}");
}

#[test]
fn certificate_is_refused_with_a_reason() {
    // 结论只在模 n 下成立，写成 expansion 证书容易被读成整数恒等。
    let (stdout, stderr, code) = run(&[
        "prove",
        "--mod-n",
        "5",
        "(x+1)^2",
        "x^2+2*x+1",
        "--cert",
        "unused_modn.json",
    ]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("不出证书"), "{stderr}");
}
