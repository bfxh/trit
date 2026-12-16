//! 一次给多份证书：`prove --check <FILE>…` 与 `ir check <FILE>…` 逐份一行，末尾汇总。

#[path = "support/bin.rs"]
mod bin;

use std::path::PathBuf;

const P: &str = "2305843009213693951";

fn path(name: &str) -> PathBuf {
    let path = PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&path);
    path
}

fn write(name: &str, body: &str) -> PathBuf {
    let path = path(name);
    std::fs::write(&path, body).expect("write fixture");
    path
}

fn prove_cert(name: &str) -> PathBuf {
    let cert = path(name);
    let (stdout, stderr, code) = bin::run(&[
        "prove",
        "(x+y+z)^10",
        "(z+y+x)^10",
        "--mod-n",
        P,
        "--cert",
        cert.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    cert
}

fn ir_cert(name: &str) -> PathBuf {
    let (stdout, stderr, code) = bin::run(&["ir", "cert", "(a & b) | (a & c) | (b & c)"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    write(name, &stdout)
}

#[test]
fn two_prove_certificates_are_both_checked_and_summarized() {
    let first = prove_cert("batch_prove_a.json");
    let second = prove_cert("batch_prove_b.json");
    let (stdout, stderr, code) = bin::run(&[
        "prove",
        "--check",
        first.to_str().unwrap(),
        second.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "stderr={stderr}");
    assert_eq!(stdout.matches("OK   ").count(), 2, "{stdout}");
    assert!(stdout.contains("2 份：2 通过，0 失败"), "{stdout}");
}

#[test]
fn one_bad_certificate_fails_the_whole_batch() {
    let good = prove_cert("batch_mixed_good.json");
    let bad = write("batch_mixed_bad.json", "{}");
    let (stdout, _, code) = bin::run(&[
        "prove",
        "--check",
        good.to_str().unwrap(),
        bad.to_str().unwrap(),
    ]);
    assert_eq!(code, 1, "{stdout}");
    assert!(stdout.contains("OK   "), "{stdout}");
    assert!(stdout.contains("FAIL "), "{stdout}");
    assert!(stdout.contains("1 通过，1 失败"), "{stdout}");
}

#[test]
fn unbaked_json_is_reported_as_invalid_json() {
    let bad = write("batch_invalid.json", "not json at all");
    let (_, stderr, code) = bin::run(&["prove", "--check", bad.to_str().unwrap()]);
    assert_eq!(code, 1, "{stderr}");
    assert!(stderr.contains("不是合法 JSON"), "{stderr}");
}

#[test]
fn stdin_cannot_be_mixed_with_files() {
    let good = prove_cert("batch_stdin_mix.json");
    let (_, stderr, code) = bin::run(&["prove", "--check", "-", good.to_str().unwrap()]);
    assert_ne!(code, 0, "stderr={stderr}");
    assert!(stderr.contains("标准输入只能单独复核"), "{stderr}");
}

#[test]
fn ir_batch_prints_one_line_per_certificate_and_a_summary() {
    let first = ir_cert("batch_ir_a.cert");
    let second = ir_cert("batch_ir_b.cert");
    let (stdout, stderr, code) = bin::run(&[
        "ir",
        "check",
        first.to_str().unwrap(),
        second.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "stderr={stderr}");
    assert_eq!(stdout.matches("OK   ").count(), 2, "{stdout}");
    assert!(stdout.contains("2 份：2 通过，0 失败"), "{stdout}");
}

#[test]
fn ir_batch_json_reports_each_item_and_the_totals() {
    let good = ir_cert("batch_ir_json_good.cert");
    let bad = write("batch_ir_json_bad.cert", "nonsense");
    let (stdout, _, code) = bin::run(&[
        "ir",
        "check",
        good.to_str().unwrap(),
        bad.to_str().unwrap(),
        "--json",
    ]);
    assert_eq!(code, 1, "{stdout}");
    let value: serde_json::Value = serde_json::from_str(&stdout).expect("json");
    assert_eq!(value["ok"], serde_json::json!(false));
    assert_eq!(value["passed"], serde_json::json!(1));
    assert_eq!(value["failed"], serde_json::json!(1));
    assert_eq!(value["items"][0]["ok"], serde_json::json!(true));
    assert_eq!(value["items"][1]["ok"], serde_json::json!(false));
    assert!(value["items"][1]["error"].is_string());
}
