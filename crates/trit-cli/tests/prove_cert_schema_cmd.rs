//! 证书的格式版本位：新证书带 `schema: 5`；`--check` 拒绝不认识的版本，旧证书照样过。

#[path = "support/bin.rs"]
mod bin;

use serde_json::Value;

fn make_cert(name: &str) -> std::path::PathBuf {
    let cert = std::path::PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&cert);
    let args = [
        "prove",
        "--mod-n",
        "2305843009213693951",
        "(x + 1)^30",
        "(1 + x)^30",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (_, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stderr={stderr}");
    cert
}

fn set_schema(path: &std::path::Path, schema: Option<u64>) {
    let text = std::fs::read_to_string(path).expect("读证书");
    let mut value: Value = serde_json::from_str(&text).expect("证书是 JSON");
    match schema {
        Some(number) => value["schema"] = serde_json::json!(number),
        None => {
            value.as_object_mut().expect("顶层是对象").remove("schema");
        }
    }
    let text = serde_json::to_string(&value).expect("写回");
    std::fs::write(path, text).expect("写证书");
}

#[test]
fn fresh_certificates_declare_schema_five() {
    let cert = make_cert("schema_new.json");
    let text = std::fs::read_to_string(cert).expect("读证书");
    let value: Value = serde_json::from_str(&text).expect("证书是 JSON");
    assert_eq!(value["schema"], 5);
}

#[test]
fn an_unknown_schema_is_rejected() {
    let cert = make_cert("schema_bad.json");
    set_schema(&cert, Some(99));
    let (_, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stderr={stderr}");
    assert!(stderr.contains("不认识"), "stderr={stderr}");
}

#[test]
fn older_schemas_and_missing_schema_still_check() {
    for schema in [Some(1), Some(2), Some(3), Some(4), None] {
        let cert = make_cert("schema_legacy.json");
        set_schema(&cert, schema);
        let (_, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
        assert_eq!(code, 0, "schema={schema:?} stderr={stderr}");
    }
}
