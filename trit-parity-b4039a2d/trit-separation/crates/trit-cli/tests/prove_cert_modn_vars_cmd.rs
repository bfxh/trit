//! 模 n 证书的 `field.vars` 与 `field.ring` 也要复核：两处都得与重算的变量表一致。
//!
//! 模展开表的键也是指数向量，第几个槽对应哪个变量全靠 `field.vars`；`field.ring` 又是
//! 用同一份变量表拼出来的。任一被改，读证书的人就会把项读到别的变量上，所以两处都要与
//! 重算逐字一致。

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

fn load(cert: &PathBuf) -> Value {
    let text = std::fs::read_to_string(cert).expect("读证书");
    serde_json::from_str(&text).expect("证书是 JSON")
}

#[test]
fn a_modn_certificate_recomputes_its_variable_table() {
    let cert = path("prove_vars_modn.json");
    let args = [
        "prove",
        "--mod-n",
        "5",
        "(x+y)^2",
        "x^2+2*x*y+y^2",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    let value = load(&cert);
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");

    let mut extra = value.clone();
    extra["field"]["vars"] = json!(["x", "y", "z"]);
    write(&extra, &cert);
    let (_, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "{stderr}");
    assert!(stderr.contains("field.vars"), "{stderr}");

    let mut renamed = value.clone();
    renamed["field"]["ring"] = json!("Z/5Z[x,w]");
    write(&renamed, &cert);
    let (_, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "{stderr}");
    assert!(stderr.contains("field.ring"), "{stderr}");
}

#[test]
fn a_multi_modn_certificate_recomputes_its_variable_table() {
    let cert = path("prove_vars_modn_multi.json");
    let args = [
        "prove",
        "--mod-n",
        "5,7",
        "(x+y)^2",
        "x^2+2*x*y+y^2",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    let value = load(&cert);
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");

    let mut extra = value.clone();
    extra["field"]["vars"] = json!(["x", "y", "z"]);
    write(&extra, &cert);
    let (_, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "{stderr}");
    assert!(stderr.contains("field.vars"), "{stderr}");

    let mut renamed = value.clone();
    renamed["field"]["ring"] = json!("Z/5Z×Z/7Z[x,w]");
    write(&renamed, &cert);
    let (_, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "{stderr}");
    assert!(stderr.contains("field.ring"), "{stderr}");
}
