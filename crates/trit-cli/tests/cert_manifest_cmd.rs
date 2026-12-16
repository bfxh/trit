//! 按清单复核：清单每行一份证书路径，相对清单所在目录解析；注释与空行跳过。

#[path = "support/bin.rs"]
mod bin;

use std::path::{Path, PathBuf};

const P: &str = "2305843009213693951";

fn path(name: &str) -> PathBuf {
    let path = PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&path);
    path
}

fn write(name: &str, body: &str) -> PathBuf {
    let path = path(name);
    std::fs::write(&path, body).expect("write fixture");
    path
}

fn prove_cert(name: &str) -> PathBuf {
    let cert = path(name);
    let (stdout, stderr, code) = bin::run(&[
        "prove",
        "(x+y+z)^10",
        "(z+y+x)^10",
        "--mod-n",
        P,
        "--cert",
        cert.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    cert
}

fn ir_cert(name: &str) -> PathBuf {
    let (stdout, stderr, code) = bin::run(&["ir", "cert", "(a & b) | (a & c) | (b & c)"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    write(name, &stdout)
}

/// 清单里写相对路径：把证书放到清单旁边的 `certs/` 下，工作目录无关。
fn layout(name: &str, list: &str, certs: &[&Path]) -> PathBuf {
    let dir = path(name);
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(dir.join("certs")).expect("mkdir");
    for (index, cert) in certs.iter().enumerate() {
        std::fs::copy(cert, dir.join(format!("certs/{index}.json"))).expect("copy cert");
    }
    std::fs::write(dir.join("list.txt"), list).expect("write list");
    dir.join("list.txt")
}

#[test]
fn a_manifest_lists_relative_certs_and_summarizes() {
    let first = prove_cert("manifest_a.json");
    let second = prove_cert("manifest_b.json");
    let dir = layout(
        "manifest_two",
        "# 两份模 n 证书\n\ncerts/0.json\ncerts/1.json\n",
        &[&first, &second],
    );
    let (stdout, stderr, code) = bin::run(&["prove", "--manifest", dir.to_str().unwrap()]);
    assert_eq!(code, 0, "stderr={stderr}");
    assert!(stdout.contains("2 份"), "{stdout}");
    assert_eq!(stdout.matches("OK   ").count(), 2, "{stdout}");
    assert!(stdout.contains("2 份：2 通过，0 失败"), "{stdout}");
}

#[test]
fn one_bad_entry_fails_the_manifest() {
    let good = prove_cert("manifest_good.json");
    let dir = layout("manifest_bad", "certs/0.json\nmissing.json\n", &[&good]);
    let (stdout, _, code) = bin::run(&["prove", "--manifest", dir.to_str().unwrap()]);
    assert_eq!(code, 1, "{stdout}");
    assert!(stdout.contains("FAIL "), "{stdout}");
    assert!(stdout.contains("1 通过，1 失败"), "{stdout}");
}

#[test]
fn a_duplicate_entry_is_refused() {
    let good = prove_cert("manifest_dup.json");
    let dir = layout("manifest_dup", "certs/0.json\ncerts/0.json\n", &[&good]);
    let (_, stderr, code) = bin::run(&["prove", "--manifest", dir.to_str().unwrap()]);
    assert_eq!(code, 1, "stderr={stderr}");
    assert!(stderr.contains("重复"), "{stderr}");
}

#[test]
fn an_empty_manifest_is_refused() {
    let dir = layout("manifest_empty", "# 只有注释\n\n", &[]);
    let (_, stderr, code) = bin::run(&["prove", "--manifest", dir.to_str().unwrap()]);
    assert_eq!(code, 1, "stderr={stderr}");
    assert!(stderr.contains("没有证书"), "{stderr}");
}

#[test]
fn a_manifest_cannot_be_combined_with_expressions() {
    let (_, stderr, code) = bin::run(&["prove", "(x+1)^2", "x^2+2*x+1", "--manifest", "list.txt"]);
    assert_ne!(code, 0, "stderr={stderr}");
}

#[test]
fn ir_manifest_reports_each_item_and_names_the_manifest() {
    let first = ir_cert("manifest_ir_a.cert");
    let second = ir_cert("manifest_ir_b.cert");
    let dir = layout(
        "manifest_ir",
        "certs/0.json\ncerts/1.json\n",
        &[&first, &second],
    );
    let (stdout, stderr, code) = bin::run(&["ir", "check", "--manifest", dir.to_str().unwrap()]);
    assert_eq!(code, 0, "stderr={stderr}");
    assert_eq!(stdout.matches("OK   ").count(), 2, "{stdout}");
    assert!(stdout.contains("2 份：2 通过，0 失败"), "{stdout}");
    let (json_out, _, code) =
        bin::run(&["ir", "check", "--manifest", dir.to_str().unwrap(), "--json"]);
    assert_eq!(code, 0, "{json_out}");
    let value: serde_json::Value = serde_json::from_str(&json_out).expect("json");
    assert_eq!(value["passed"], serde_json::json!(2));
    assert!(value["manifest"].is_string(), "{json_out}");
}
