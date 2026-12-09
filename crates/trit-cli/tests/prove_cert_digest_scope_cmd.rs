//! `--cert-digest` 的适用范围：只有模 n 证书有项表，gf2/gf3/赋值网格在参数层就拒。

#[path = "support/bin.rs"]
mod bin;

use std::path::PathBuf;

fn cert(name: &str) -> PathBuf {
    let path = PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&path);
    path
}

fn rejected(backend: &str, left: &str, right: &str, name: &str) {
    let path = cert(name);
    let args = [
        "prove",
        left,
        right,
        backend,
        "--cert",
        path.to_str().unwrap(),
        "--cert-digest",
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("--cert-digest"), "{stderr}");
    assert!(stderr.contains(backend), "{stderr}");
    assert!(!path.exists(), "参数层就该拒，不该落证书：{stderr}");
}

#[test]
fn digest_with_gf2_is_rejected_at_the_cli() {
    rejected("--gf2", "(x+1)^2", "(1+x)^2", "scope_gf2.json");
}

#[test]
fn digest_with_gf3_is_rejected_at_the_cli() {
    rejected("--gf3", "(x+1)^20", "(1+x)^20", "scope_gf3.json");
}

#[test]
fn digest_with_the_witness_grid_is_rejected_at_the_cli() {
    rejected("--witness", "(x+1)^2", "(1+x)^2", "scope_witness.json");
}
