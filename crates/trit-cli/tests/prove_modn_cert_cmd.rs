//! `--mod-n` 证书的复核测试：证书能不能被独立检查器认出来，以及改一处会不会被拒。

use std::path::PathBuf;

#[path = "support/bin.rs"]
#[allow(dead_code)]
mod bin;

use bin::run;

fn scratch(name: &str) -> PathBuf {
    PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name)
}

/// 三处测试共用同一对式子，只有证书路径不同。
fn prove_and_cert(cert: &str) -> (String, String, i32) {
    run(&[
        "prove",
        "--mod-n",
        "5",
        "(x+1)^2",
        "x^2+2*x+1",
        "--cert",
        cert,
    ])
}

#[test]
fn certificate_roundtrips_through_check() {
    let cert = scratch("modn_roundtrip.json");
    let _ = std::fs::remove_file(&cert);
    let (stdout, stderr, code) = prove_and_cert(cert.to_str().unwrap());
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("kind=modn-expansion"), "{stdout}");

    // 复核输出必须带模数：这张表只证明「模 5 下相等」，不能读成整数恒等。
    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("Z/5Z"), "{stdout}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
}

#[test]
fn tampered_modn_certificate_is_rejected() {
    let cert = scratch("modn_tampered.json");
    let _ = std::fs::remove_file(&cert);
    let (_, stderr, code) = prove_and_cert(cert.to_str().unwrap());
    assert_eq!(code, 0, "stderr={stderr}");

    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: serde_json::Value = serde_json::from_str(&text).expect("证书是 JSON");
    value["certificate"]["lhs"][0][1] = serde_json::json!(2);
    std::fs::write(&cert, serde_json::to_string_pretty(&value).expect("序列化")).expect("写回证书");

    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("不一致"), "{stderr}");
}

#[test]
fn a_promoted_certificate_recomputes_its_bound() {
    let cert = scratch("modn_promoted.json");
    let args = [
        "prove",
        "--mod-n",
        "2305843009213693951",
        "(x+y+z)^30",
        "(z+y+x)^30",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (_, stderr, code) = run(&args);
    assert_eq!(code, 0, "stderr={stderr}");

    let text = std::fs::read_to_string(&cert).expect("读证书");
    let value: serde_json::Value = serde_json::from_str(&text).expect("证书是 JSON");
    assert_eq!(value["strength"], "integer");
    assert_eq!(value["certificate"]["integer_bound"], 411782264189298u64);

    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    // 必须落在「→ 整数恒等」那一支：`不是整数恒等` 里也有「整数恒等」四个字。
    assert!(stdout.contains("→ 整数恒等"), "{stdout}");
    assert!(!stdout.contains("不是整数恒等"), "{stdout}");
}

#[test]
fn rewriting_the_whole_statement_is_out_of_scope() {
    // 自包含证书的边界：把 statement、modulus、项表一起改掉，就是一个新命题的有效证书。
    // `--check` 不负责证明「这份证书是我当初发的那份」——那需要哈希或签名。
    let cert = scratch("modn_rewritten.json");
    let _ = std::fs::remove_file(&cert);
    let (_, stderr, code) = prove_and_cert(cert.to_str().unwrap());
    assert_eq!(code, 0, "stderr={stderr}");

    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: serde_json::Value = serde_json::from_str(&text).expect("证书是 JSON");
    value["certificate"]["modulus"] = serde_json::json!(7);
    value["field"]["modulus"] = serde_json::json!(7);
    value["field"]["ring"] = serde_json::json!("Z/7Z");
    std::fs::write(&cert, serde_json::to_string_pretty(&value).expect("序列化")).expect("写回证书");

    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("Z/7Z"), "{stdout}");
}
