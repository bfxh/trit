//! `--check -f json`：模 `n` 证书带 `tables`（摘要 / 完整），其它后端不带。

#[path = "support/bin.rs"]
mod bin;

use std::path::{Path, PathBuf};

use serde_json::Value;

const P: &str = "2305843009213693951";
const Q: &str = "2305843009213693953";
const R: &str = "2305843009213693955";

fn path(name: &str) -> PathBuf {
    let path = PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&path);
    path
}

/// 产出一份证书：`moduli` 为空时用 `--gf3` 证一条单变量恒等式。
fn certificate(name: &str, moduli: &str, digest: bool) -> PathBuf {
    let cert = path(name);
    let mut args = vec!["prove".to_string(), "--cert".to_string()];
    args.push(cert.to_str().unwrap().to_string());
    if moduli.is_empty() {
        args.extend(["--gf3", "(x+1)^2", "x^2+2*x+1"].map(str::to_string));
    } else {
        args.extend(["--mod-n".to_string(), moduli.to_string()]);
        args.extend(["(x+y+z)^20".to_string(), "(z+y+x)^20".to_string()]);
        if digest {
            args.push("--cert-digest".to_string());
        }
    }
    let (stdout, stderr, code) = bin::run(&args.iter().map(String::as_str).collect::<Vec<_>>());
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    cert
}

fn check_json(cert: &Path) -> Value {
    let (stdout, stderr, code) =
        bin::run(&["prove", "--check", cert.to_str().unwrap(), "-f", "json"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    serde_json::from_str(&stdout).expect("复核输出应是 JSON")
}

#[test]
fn a_digest_certificate_reports_sha256_tables() {
    let value = check_json(&certificate("json_single_digest.json", P, true));
    assert_eq!(value["tables"], "sha256", "{value}");
    assert_eq!(value["checked"], true, "{value}");
}

#[test]
fn a_full_certificate_reports_full_tables() {
    let value = check_json(&certificate("json_single_full.json", P, false));
    assert_eq!(value["tables"], "full", "{value}");
}

#[test]
fn a_multi_certificate_reports_sha256_tables() {
    let value = check_json(&certificate(
        "json_multi_digest.json",
        &format!("{P},{Q},{R}"),
        true,
    ));
    assert_eq!(value["tables"], "sha256", "{value}");
    assert_eq!(value["verdict"], "proven", "{value}");
}

#[test]
fn other_backends_have_no_tables_key() {
    let value = check_json(&certificate("json_gf3.json", "", false));
    assert_eq!(value["backend"], "gf3", "{value}");
    assert!(value.get("tables").is_none(), "{value}");
}
