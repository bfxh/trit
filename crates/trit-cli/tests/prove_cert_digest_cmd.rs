//! 摘要证书：`--cert-digest` 只存每模数一份 SHA-256，`--check` 照样能判，改一位就拒。

#[path = "support/bin.rs"]
mod bin;

use serde_json::Value;

fn make_cert(name: &str) -> std::path::PathBuf {
    let cert = std::path::PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&cert);
    let args = [
        "prove",
        "--mod-n",
        "2305843009213693951,2305843009213693953",
        "(x+y+z)^40",
        "(z+y+x)^40",
        "--cert",
        cert.to_str().unwrap(),
        "--cert-digest",
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    cert
}

#[test]
fn digest_certificate_is_tiny_and_checks() {
    let cert = make_cert("digest_small.json");
    let bytes = std::fs::metadata(&cert).expect("证书存在").len();
    assert!(bytes < 1024, "摘要证书应小于 1 KB，实际 {bytes}");
    let text = std::fs::read_to_string(&cert).expect("读证书");
    let value: Value = serde_json::from_str(&text).expect("证书是 JSON");
    assert_eq!(value["certificate"]["tables"], "sha256");
    let recorded = value["certificate"]["lhs"].as_array().expect("摘要数组");
    assert_eq!(recorded.len(), 2);
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("复核通过"), "{stdout}");
}

#[test]
fn a_doctored_digest_is_rejected_by_modulus() {
    let cert = make_cert("digest_bad.json");
    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: Value = serde_json::from_str(&text).expect("证书是 JSON");
    let recorded = value["certificate"]["lhs"][1].clone();
    let recorded = recorded.as_str().expect("摘要");
    let (count, hex) = recorded.split_once(':').expect("项数:摘要");
    let flip = if hex.ends_with('0') { "1" } else { "0" };
    value["certificate"]["lhs"][1] = format!("{count}:{}{flip}", &hex[..63]).into();
    std::fs::write(&cert, serde_json::to_string(&value).expect("写回")).expect("写证书");
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("摘要与复算结果不一致"), "{stderr}");
    assert!(stderr.contains("2305843009213693953"), "{stderr}");
}

#[test]
fn an_unknown_table_form_is_rejected() {
    let cert = make_cert("digest_unknown.json");
    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: Value = serde_json::from_str(&text).expect("证书是 JSON");
    value["certificate"]["tables"] = Value::from("md5");
    std::fs::write(&cert, serde_json::to_string(&value).expect("写回")).expect("写证书");
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("不认识"), "{stderr}");
}
