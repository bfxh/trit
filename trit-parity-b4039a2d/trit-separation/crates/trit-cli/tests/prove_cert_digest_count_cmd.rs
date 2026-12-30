//! 摘要里的项数前缀：`lhs` 每项是 `项数:sha256`，改项数会被单独点名，旧式纯摘要照认。

#[path = "support/bin.rs"]
mod bin;

use serde_json::Value;

fn make_cert(name: &str, moduli: &str) -> std::path::PathBuf {
    let cert = std::path::PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&cert);
    let args = [
        "prove",
        "--mod-n",
        moduli,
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
fn each_digest_carries_its_term_count() {
    // `(x+y+z)^40` 有 861 项：C(42,2)。
    let single = make_cert("count_single.json", "2305843009213693951");
    let text = std::fs::read_to_string(&single).expect("读证书");
    let value: Value = serde_json::from_str(&text).expect("证书是 JSON");
    let record = value["certificate"]["lhs"].as_str().expect("单模摘要");
    assert!(record.starts_with("861:"), "{record}");

    let multi = make_cert(
        "count_multi.json",
        "2305843009213693951,2305843009213693953",
    );
    let text = std::fs::read_to_string(&multi).expect("读证书");
    let value: Value = serde_json::from_str(&text).expect("证书是 JSON");
    let items = value["certificate"]["lhs"].as_array().expect("摘要数组");
    assert_eq!(items.len(), 2);
    for item in items {
        assert!(item.as_str().expect("摘要").starts_with("861:"), "{item}");
    }
    let (stdout, stderr, code) = bin::run(&["prove", "--check", multi.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
}

#[test]
fn a_doctored_count_is_rejected_by_itself() {
    let cert = make_cert("count_bad.json", "2305843009213693951");
    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: Value = serde_json::from_str(&text).expect("证书是 JSON");
    let record = value["certificate"]["lhs"]
        .as_str()
        .expect("摘要")
        .to_string();
    let tail = &record[record.find(':').expect("有项数")..];
    value["certificate"]["lhs"] = Value::from(format!("862{tail}"));
    std::fs::write(&cert, serde_json::to_string(&value).expect("写回")).expect("写证书");
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("表有 862 项，复算得到 861 项"), "{stderr}");
}

#[test]
fn a_legacy_digest_without_the_count_still_checks() {
    let cert = make_cert("count_legacy.json", "2305843009213693951");
    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: Value = serde_json::from_str(&text).expect("证书是 JSON");
    let record = value["certificate"]["lhs"]
        .as_str()
        .expect("摘要")
        .to_string();
    let hex = record.split_once(':').expect("有项数").1.to_string();
    value["certificate"]["lhs"] = Value::from(hex);
    std::fs::write(&cert, serde_json::to_string(&value).expect("写回")).expect("写证书");
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
}
