//! 证书落盘的形状：紧凑（单行）、证成时只有一张表、不写冗余的 `rhs`。

#[path = "support/bin.rs"]
mod bin;

#[test]
fn certificate_is_compact_and_single_table() {
    let cert = std::path::PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join("shape.json");
    let _ = std::fs::remove_file(&cert);
    let args = [
        "prove",
        "--mod-n",
        "2305843009213693951,2305843009213693953,2305843009213693955",
        "(x+y+z)^30",
        "(z+y+x)^30",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (_, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stderr={stderr}");

    let text = std::fs::read_to_string(&cert).expect("读证书");
    // 缩进会把表撑成四倍，落盘必须是一行。
    assert_eq!(text.lines().count(), 1, "证书不是紧凑 JSON");
    assert!(text.len() < 200_000, "体积 {} 超出预期", text.len());

    let value: serde_json::Value = serde_json::from_str(&text).expect("证书是 JSON");
    let cert = &value["certificate"];
    assert_eq!(cert["kind"], "modn-multi");
    assert!(cert.get("rhs").is_none(), "证成不该写 rhs: {cert}");
    let tables = cert["lhs"].as_array().expect("lhs 是数组");
    assert_eq!(tables.len(), 3, "三个模数各一张表");
}

#[test]
fn a_single_modulus_certificate_is_one_table_too() {
    let cert = std::path::PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join("single_shape.json");
    let _ = std::fs::remove_file(&cert);
    let args = [
        "prove",
        "--mod-n",
        "2305843009213693951",
        "(x+1)^1000",
        "(x+1)^1000",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (_, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stderr={stderr}");

    let text = std::fs::read_to_string(&cert).expect("读证书");
    assert_eq!(text.lines().count(), 1, "证书不是紧凑 JSON");
    let value: serde_json::Value = serde_json::from_str(&text).expect("证书是 JSON");
    let cert = &value["certificate"];
    assert_eq!(cert["kind"], "modn-expansion");
    assert!(cert.get("rhs").is_none(), "证成不该写 rhs: {cert}");
}
