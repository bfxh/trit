//! 证书复核的负例：动过一张表就得拒，而且要指名是哪个模数。

#[path = "support/bin.rs"]
mod bin;

use serde_json::Value;

#[test]
fn a_doctored_table_is_rejected_by_name() {
    let cert = std::path::PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join("tamper_multi.json");
    let _ = std::fs::remove_file(&cert);
    let args = [
        "prove",
        "--mod-n",
        "2305843009213693951,2305843009213693953,2305843009213693955",
        "(x+y+z)^20",
        "(z+y+x)^20",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (_, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stderr={stderr}");
    let mut doc: Value =
        serde_json::from_str(&std::fs::read_to_string(&cert).expect("读证书")).expect("解析证书");
    // 第二个模数那张表的首项系数本来是 1，改成 7 就该被复算抓出来。
    doc["certificate"]["lhs"][1][0][1] = Value::from(7);
    std::fs::write(&cert, serde_json::to_string(&doc).expect("序列化")).expect("写回证书");
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("展开表与复算结果不一致"), "{stderr}");
    assert!(stderr.contains("2305843009213693953"), "{stderr}");
}
