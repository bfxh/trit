//! `trit prove --mod-n` 的证伪证书：两张模展开表 + 反例，`--check` 先复算表再认反例。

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
fn a_modn_refuted_certificate_roundtrips_and_rejects_tampering() {
    let cert = path("prove_modn_refuted.json");
    let args = [
        "prove",
        "--mod-n",
        "7",
        "(x+1)^3",
        "x^3+1",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    let text = std::fs::read_to_string(&cert).expect("读证书");
    let value: Value = serde_json::from_str(&text).expect("证书是 JSON");
    assert_eq!(value["verdict"], "refuted", "{value}");
    assert_eq!(value["certificate"]["kind"], "modn-expansion", "{value}");
    assert_eq!(value["certificate"]["modulus"], 7, "{value}");
    assert!(
        value["certificate"]["rhs"].is_array(),
        "证伪证书要两侧各一张表：{value}"
    );
    assert_eq!(
        value["counterexample"]["term"],
        json!([1, 0, 0, 0, 0, 0, 0, 0])
    );

    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("refuted"), "{stdout}");
}

#[test]
fn a_tampered_modn_refuted_certificate_is_rejected() {
    let cert = path("prove_modn_refuted_tamper.json");
    let args = [
        "prove",
        "--mod-n",
        "7",
        "(x+1)^3",
        "x^3+1",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    let text = std::fs::read_to_string(&cert).expect("读证书");
    let value: Value = serde_json::from_str(&text).expect("证书是 JSON");

    let mut bad_table = value.clone();
    bad_table["certificate"]["lhs"][0][1] = json!("E");
    write(&bad_table, &cert);
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("左侧展开表"), "{stderr}");

    let mut bad_term = value.clone();
    bad_term["counterexample"]["term"] = json!([2, 0, 0, 0, 0, 0, 0, 0]);
    write(&bad_term, &cert);
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("反例与复算结果不一致"), "{stderr}");
}
