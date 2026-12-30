//! `trit prove --int` 的证伪证书：两张展开表 + 反例，`--check` 先复算表再认反例。

#[path = "support/bin.rs"]
mod bin;

use std::path::PathBuf;

use serde_json::{Value, json};

fn path(name: &str) -> PathBuf {
    let path = PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&path);
    path
}

#[test]
fn a_refuted_certificate_roundtrips_and_rejects_tampering() {
    let cert = path("prove_int_refuted.json");
    let args = [
        "prove",
        "--int",
        "(x+1)^2",
        "x^2+1",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: Value = serde_json::from_str(&text).expect("证书是 JSON");
    assert_eq!(value["verdict"], "refuted", "{value}");
    assert_eq!(value["certificate"]["kind"], "expansion", "{value}");
    assert_eq!(
        value["counterexample"]["term"],
        json!([1, 0, 0, 0, 0, 0, 0, 0])
    );

    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("复核通过：z / refuted"), "{stdout}");

    value["certificate"]["lhs"]["1,0,0"] = json!("3");
    std::fs::write(&cert, serde_json::to_string_pretty(&value).expect("序列化")).expect("写回证书");
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("左侧展开表"), "{stderr}");
}
