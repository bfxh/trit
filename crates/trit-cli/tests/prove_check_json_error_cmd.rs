//! `--check -f json` 的失败也要能给脚本解析：`checked=false` + `error` + `reason`。

#[path = "support/bin.rs"]
mod bin;

use std::path::{Path, PathBuf};

use serde_json::{Value, json};

const P: &str = "2305843009213693951";

fn path(name: &str) -> PathBuf {
    let path = PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&path);
    path
}

fn record(name: &str, certificate: Value) -> PathBuf {
    let path = path(name);
    let body = json!({
        "backend": "modn",
        "statement": {"lhs": "(x+1)^2", "rhs": "x^2+2*x+1"},
        "verdict": "unknown",
        "reason": {"kind": "pre-screen-too-large"},
        "certificate": certificate,
    });
    std::fs::write(&path, body.to_string()).unwrap();
    path
}

fn certificate(name: &str) -> PathBuf {
    let cert = path(name);
    let args = [
        "prove",
        "--mod-n",
        P,
        "(x+y+z)^20",
        "(z+y+x)^20",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    cert
}

fn check_json(cert: &Path) -> Value {
    let (stdout, stderr, code) =
        bin::run(&["prove", "--check", cert.to_str().unwrap(), "-f", "json"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.is_empty(), "{stderr}");
    serde_json::from_str(&stdout).expect("失败输出应是 JSON")
}

#[test]
fn a_record_without_certificate_reports_its_reason() {
    let value = check_json(&record("json_error_not_cert.json", Value::Null));
    assert_eq!(value["checked"], false, "{value}");
    assert_eq!(value["reason"], "not-a-certificate", "{value}");
    assert!(
        value["error"].as_str().unwrap().contains("不是证书"),
        "{value}"
    );
}

#[test]
fn a_tampered_certificate_reports_check_failed() {
    let cert = certificate("json_error_tampered.json");
    let mut value: Value = serde_json::from_str(&std::fs::read_to_string(&cert).unwrap()).unwrap();
    value["statement"]["rhs"] = json!("0");
    std::fs::write(&cert, value.to_string()).unwrap();
    let value = check_json(&cert);
    assert_eq!(value["checked"], false, "{value}");
    assert_eq!(value["reason"], "check-failed", "{value}");
}

#[test]
fn invalid_json_reports_its_reason() {
    let file = path("json_error_bad.json");
    std::fs::write(&file, "not json").unwrap();
    let value = check_json(&file);
    assert_eq!(value["reason"], "invalid-json", "{value}");
}

#[test]
fn text_mode_still_writes_stderr_and_stdout_stays_empty() {
    let file = record("json_error_text.json", Value::Null);
    let (stdout, stderr, code) = bin::run(&["prove", "--check", file.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stdout.is_empty(), "{stdout}");
    assert!(stderr.contains("复核失败"), "{stderr}");
    assert!(stderr.contains("不是证书"), "{stderr}");
}
