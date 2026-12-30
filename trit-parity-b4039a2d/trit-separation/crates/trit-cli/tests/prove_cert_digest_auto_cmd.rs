//! 自动流水线在摘要模式下的两条出口：降级证书落摘要，整数证书告警说摘要不适用。

#[path = "support/bin.rs"]
mod bin;

use serde_json::Value;

fn read(path: &std::path::Path) -> Value {
    let text = std::fs::read_to_string(path).expect("读证书");
    serde_json::from_str(&text).expect("证书是 JSON")
}

#[test]
fn a_degraded_auto_certificate_carries_digests() {
    let cert = std::path::PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join("auto_digest.json");
    let _ = std::fs::remove_file(&cert);
    let args = [
        "prove",
        "(x+y+z)^40",
        "(z+y+x)^40",
        "--max-terms",
        "5",
        "--cert",
        cert.to_str().unwrap(),
        "--cert-digest",
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    let bytes = std::fs::metadata(&cert).expect("证书存在").len();
    assert!(bytes < 1024, "摘要降级证书应小于 1 KB，实际 {bytes}");
    let value = read(&cert);
    assert_eq!(value["certificate"]["kind"], "modn-expansion");
    assert_eq!(value["certificate"]["tables"], "sha256");
    assert!(value["certificate"]["rhs"].is_null(), "摘要模式不落 rhs");
    assert!(
        value["certificate"]["lhs"]
            .as_str()
            .expect("摘要")
            .starts_with("861:")
    );
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("复核通过"), "{stdout}");
}

#[test]
fn an_integer_certificate_says_digest_is_ignored() {
    let cert = std::path::PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join("auto_int.json");
    let _ = std::fs::remove_file(&cert);
    let args = [
        "prove",
        "(x+y)^3",
        "(y+x)^3",
        "--cert",
        cert.to_str().unwrap(),
        "--cert-digest",
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("--cert-digest 已忽略"), "{stderr}");
    let value = read(&cert);
    assert_eq!(value["certificate"]["kind"], "expansion");
    assert!(
        value["certificate"]["tables"].is_null(),
        "整数证书不声明摘要"
    );
    assert!(
        value["certificate"]["lhs"].is_object(),
        "整数证书落完整系数表"
    );
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
}

#[test]
fn a_degraded_certificate_without_the_switch_keeps_the_tables() {
    let cert = std::path::PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join("auto_full.json");
    let _ = std::fs::remove_file(&cert);
    let args = [
        "prove",
        "(x+y+z)^40",
        "(z+y+x)^40",
        "--max-terms",
        "5",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    let value = read(&cert);
    assert!(value["certificate"]["tables"].is_null());
    assert!(value["certificate"]["lhs"].is_array());
    assert!(value["certificate"]["rhs"].is_array());
}
