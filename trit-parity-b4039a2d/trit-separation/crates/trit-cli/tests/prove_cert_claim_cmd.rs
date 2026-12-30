//! 证书里的强度标注（`integer_bound` / `strength`）也要复核：记了就得以重算为准。

#[path = "support/bin.rs"]
mod bin;

use std::path::PathBuf;

use serde_json::{Value, json};

fn path(name: &str) -> PathBuf {
    let path = PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&path);
    path
}

fn write(value: &Value, cert: &PathBuf) {
    let text = serde_json::to_string_pretty(value).expect("序列化");
    std::fs::write(cert, text).expect("写回证书");
}

#[test]
fn a_single_modulus_bound_must_match_the_recomputation() {
    let cert = path("prove_claim_single.json");
    let args = [
        "prove",
        "--mod-n",
        "11",
        "(x+1)^2",
        "x^2+2*x+1",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    let text = std::fs::read_to_string(&cert).expect("读证书");
    let value: Value = serde_json::from_str(&text).expect("证书是 JSON");
    assert_eq!(value["strength"], "integer", "{value}");
    assert_eq!(value["certificate"]["integer_bound"], json!(8), "{value}");
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");

    let mut bad_bound = value.clone();
    bad_bound["certificate"]["integer_bound"] = json!(9);
    write(&bad_bound, &cert);
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("integer_bound"), "{stderr}");

    let mut bad_strength = value.clone();
    bad_strength["strength"] = json!("modn");
    write(&bad_strength, &cert);
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("strength"), "{stderr}");
}

#[test]
fn a_multi_modulus_bound_must_match_the_recomputation() {
    let cert = path("prove_claim_multi.json");
    let args = [
        "prove",
        "--mod-n",
        "5,7",
        "(x+y)^3",
        "x^3+3*x^2*y+3*x*y^2+y^3",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: Value = serde_json::from_str(&text).expect("证书是 JSON");
    assert_eq!(value["certificate"]["integer_bound"].as_str(), Some("16"));
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");

    value["certificate"]["integer_bound"] = json!("17");
    write(&value, &cert);
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("integer_bound"), "{stderr}");
}
