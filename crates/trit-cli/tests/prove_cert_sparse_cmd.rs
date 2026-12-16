//! 指数向量只落到最后一个非零位：`[3,2,109,0,0,0,0,0]` 落盘成 `[3,2,109]`。
//!
//! 这条约束只有读侧补零兜着是不够的——要是写侧又写满 8 位，体积就悄悄涨回去，
//! 而所有复核逻辑照样通过。所以这里直接量落盘的形状。

#[path = "support/bin.rs"]
mod bin;

use serde_json::Value;

fn certificate(name: &str, args: &[&str]) -> Value {
    let cert = std::path::PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&cert);
    let mut argv = vec!["prove"];
    argv.extend_from_slice(args);
    argv.push("--cert");
    let path = cert.to_str().unwrap();
    argv.push(path);
    let (_, stderr, code) = bin::run(&argv);
    assert_eq!(code, 0, "stderr={stderr}");
    let text = std::fs::read_to_string(&cert).expect("读证书");
    serde_json::from_str(&text).expect("证书是 JSON")
}

#[test]
fn exponent_vectors_stop_at_the_last_nonzero_axis() {
    let value = certificate(
        "sparse_multi.json",
        &[
            "--mod-n",
            "2305843009213693951,2305843009213693953",
            "(x+y+z)^30",
            "(z+y+x)^30",
        ],
    );
    let tables = value["certificate"]["lhs"].as_array().expect("lhs 是数组");
    let mut seen_three = false;
    for table in tables {
        for row in table.as_array().expect("项表是数组") {
            let term = row[0].as_array().expect("指数向量是数组");
            assert!(
                term.len() <= 3,
                "三项式的指数向量不该超过 3 位，收到 {term:?}"
            );
            seen_three |= term.len() == 3;
        }
    }
    assert!(seen_three, "至少有一项用满三个轴");
}

#[test]
fn a_sparse_certificate_still_checks() {
    let cert = std::path::PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join("sparse_check.json");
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
    let (_, stderr, code) = bin::run(&["prove", "--check", path]);
    assert_eq!(code, 0, "stderr={stderr}");
}
