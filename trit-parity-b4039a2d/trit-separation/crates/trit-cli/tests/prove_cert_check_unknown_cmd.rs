//! `--check` 只吃证书：拿到「判不了 / 拒证」的记录（`verdict=unknown`、没有 certificate）要说清楚。

#[path = "support/bin.rs"]
mod bin;

use std::path::PathBuf;

fn path(name: &str) -> PathBuf {
    let path = PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&path);
    path
}

#[test]
fn a_refused_record_is_not_a_certificate() {
    let cert = path("not_cert_auto.json");
    let args = [
        "prove",
        "(x+y+z)^400",
        "(z+y+x)^400",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("不是证书"), "{stderr}");
    assert!(stderr.contains("pre-screen-too-large"), "{stderr}");
}

#[test]
fn a_witness_miss_is_not_a_certificate() {
    let cert = path("not_cert_witness.json");
    let args = [
        "prove",
        "--witness",
        "(x+1)^200",
        "(1+x)^200",
        "--cert",
        cert.to_str().unwrap(),
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    let (stdout, stderr, code) = bin::run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("不是证书"), "{stderr}");
    assert!(stderr.contains("overflow"), "{stderr}");
}
