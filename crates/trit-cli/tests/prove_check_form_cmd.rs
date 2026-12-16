//! 摘要证书的复核输出要自报家门：表形态（摘要 / 完整）与项数。

#[path = "support/bin.rs"]
mod bin;

use std::path::PathBuf;

const P: &str = "2305843009213693951";
const Q: &str = "2305843009213693953";
const R: &str = "2305843009213693955";

fn path(name: &str) -> PathBuf {
    let path = PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&path);
    path
}

fn prove(name: &str, moduli: &str, digest: bool) -> String {
    let cert = path(name);
    let mut args = vec![
        "prove",
        "--mod-n",
        moduli,
        "(x+y+z)^20",
        "(z+y+x)^20",
        "--cert",
        cert.to_str().unwrap(),
    ];
    if digest {
        args.push("--cert-digest");
    }
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    stdout
}

#[test]
fn a_digest_single_certificate_says_so() {
    let stdout = prove("form_single_digest.json", P, true);
    assert!(stdout.contains("摘要表 231 项"), "{stdout}");
}

#[test]
fn a_full_single_certificate_says_so() {
    let stdout = prove("form_single_full.json", P, false);
    assert!(stdout.contains("完整表 231 项"), "{stdout}");
}

#[test]
fn a_digest_multi_certificate_says_so() {
    let stdout = prove("form_multi_digest.json", &format!("{P},{Q},{R}"), true);
    assert!(stdout.contains("摘要表 231 项"), "{stdout}");
    assert!(stdout.contains("3 个模数"), "{stdout}");
}

#[test]
fn a_full_multi_certificate_says_so() {
    let stdout = prove("form_multi_full.json", &format!("{P},{Q},{R}"), false);
    assert!(stdout.contains("完整表 231 项"), "{stdout}");
}
