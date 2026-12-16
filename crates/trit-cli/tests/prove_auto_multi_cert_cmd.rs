//! 多模证书的独立复核：强度由复核器自己重算，不认证书里的 `integer_bound` 缓存。

#[path = "support/bin.rs"]
mod bin;

#[test]
fn multi_certificate_check_recomputes_the_bound() {
    let cert = std::path::PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join("multi_bound.json");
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
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("→ 整数恒等"), "{stdout}");
    assert!(!stdout.contains("不是整数恒等"), "{stdout}");
}
