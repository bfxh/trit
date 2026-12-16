//! 证书里的系数是 6 bit 编码的字符串：形状、往返，以及坏编码被拒。

#[path = "support/bin.rs"]
mod bin;

use serde_json::Value;

fn certificate(name: &str) -> (std::path::PathBuf, Value) {
    let cert = std::path::PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&cert);
    let path = cert.to_str().unwrap();
    let (_, stderr, code) = bin::run(&[
        "prove",
        "--mod-n",
        "2305843009213693951,2305843009213693953",
        "(x+y+z)^30",
        "(z+y+x)^30",
        "--cert",
        path,
    ]);
    assert_eq!(code, 0, "stderr={stderr}");
    let text = std::fs::read_to_string(&cert).expect("读证书");
    (cert, serde_json::from_str(&text).expect("证书是 JSON"))
}

#[test]
fn coefficients_are_encoded_strings() {
    let (_, value) = certificate("coeff_shape.json");
    let row = &value["certificate"]["lhs"][0][0];
    let coeff = row[1].as_str().expect("系数应当编码成字符串");
    // 首项是纯 `z^30`，系数 1 —— 编码后退化成单个字符。
    assert_eq!(coeff.len(), 1, "纯单项式的系数应当只有一个字符：{coeff:?}");
}

#[test]
fn a_broken_coefficient_encoding_is_rejected() {
    let (cert, mut value) = certificate("coeff_bad.json");
    value["certificate"]["lhs"][0][0][1] = Value::from("B\n");
    std::fs::write(&cert, serde_json::to_string(&value).expect("序列化")).expect("写回");
    let (_, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stderr={stderr}");
    assert!(stderr.contains("字母表"), "stderr={stderr}");
}
