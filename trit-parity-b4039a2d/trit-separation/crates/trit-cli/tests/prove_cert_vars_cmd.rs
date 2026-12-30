//! 整数证书的变量表与强度也要复核：`field.vars`、`certificate.vars` 都得与重算一致。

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
fn a_z_certificate_recomputes_both_variable_tables() {
    let cert = path("prove_vars_z.json");
    let args = [
        "prove",
        "--int",
        "(x+y)^2",
        "x^2+2*x*y+y^2",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    let text = std::fs::read_to_string(&cert).expect("读证书");
    let value: Value = serde_json::from_str(&text).expect("证书是 JSON");
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");

    let mut bad_cert = value.clone();
    bad_cert["certificate"]["vars"] = json!(["x", "y", "z"]);
    write(&bad_cert, &cert);
    let (_, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "{stderr}");
    assert!(stderr.contains("certificate.vars"), "{stderr}");

    let mut bad_field = value.clone();
    bad_field["field"]["vars"] = json!(["x", "y", "z"]);
    write(&bad_field, &cert);
    let (_, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "{stderr}");
    assert!(stderr.contains("field.vars"), "{stderr}");
}

#[test]
fn a_z_certificate_keeps_its_strength_and_names_real_variables() {
    let cert = path("prove_vars_z2.json");
    let args = [
        "prove",
        "--int",
        "(x+y)^2",
        "x^2+2*x*y+y^2",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    let text = std::fs::read_to_string(&cert).expect("读证书");
    let value: Value = serde_json::from_str(&text).expect("证书是 JSON");

    let mut renamed = value.clone();
    renamed["certificate"]["vars"] = json!(["x", "w"]);
    renamed["field"]["vars"] = json!(["x", "w"]);
    write(&renamed, &cert);
    let (_, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "{stderr}");
    assert!(stderr.contains("certificate.vars"), "{stderr}");

    let mut weak = value.clone();
    weak["strength"] = json!("modn");
    write(&weak, &cert);
    let (_, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "{stderr}");
    assert!(stderr.contains("strength"), "{stderr}");
}
