//! 证书路径写 `-` 就从标准输入读：`prove --check` 与 `ir check` 走同一条读法。

#[path = "support/bin.rs"]
mod bin;

use std::io::Write;
use std::path::PathBuf;
use std::process::{Command, Stdio};

const P: &str = "2305843009213693951";

fn path(name: &str) -> PathBuf {
    let path = PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&path);
    path
}

fn run_stdin(args: &[&str], input: &str) -> (String, String, i32) {
    let mut child = Command::new(bin::trit())
        .args(args)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .expect("failed to run trit binary");
    child
        .stdin
        .take()
        .expect("stdin pipe")
        .write_all(input.as_bytes())
        .expect("write stdin");
    let output = child.wait_with_output().expect("wait for trit");
    let stdout = String::from_utf8_lossy(&output.stdout).to_string();
    let stderr = String::from_utf8_lossy(&output.stderr).to_string();
    (stdout, stderr, output.status.code().unwrap_or(-1))
}

fn prove_cert() -> String {
    let cert = path("stdin_prove.json");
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
    std::fs::read_to_string(&cert).expect("read certificate")
}

fn ir_cert() -> String {
    let (stdout, stderr, code) = bin::run(&["ir", "cert", "(a & b) | (a & c) | (b & c)"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    stdout
}

#[test]
fn a_prove_certificate_piped_on_stdin_is_checked() {
    let (stdout, stderr, code) = run_stdin(&["prove", "--check", "-"], &prove_cert());
    assert_eq!(code, 0, "stderr={stderr}");
    assert!(stdout.contains("复核通过"), "{stdout}");
}

#[test]
fn an_ir_certificate_piped_on_stdin_passes() {
    let (stdout, stderr, code) = run_stdin(&["ir", "check", "-"], &ir_cert());
    assert_eq!(code, 0, "stderr={stderr}");
    assert!(stdout.contains("OK   <stdin>"), "{stdout}");
}

#[test]
fn a_tampered_ir_certificate_on_stdin_is_refused() {
    let cert = ir_cert();
    let (head, truth) = cert.rsplit_once("truth ").expect("truth line");
    let mut digits: Vec<char> = truth.trim().chars().collect();
    digits[0] = if digits[0] == '0' { '2' } else { '0' };
    let tampered = format!("{head}truth {}\n", digits.into_iter().collect::<String>());
    let (stdout, _, code) = run_stdin(&["ir", "check", "-"], &tampered);
    assert_eq!(code, 1, "{stdout}");
    assert!(stdout.contains("FAIL <stdin>"), "{stdout}");
}

#[test]
fn a_stdin_failure_in_json_stays_parseable() {
    let (stdout, _, code) = run_stdin(&["ir", "check", "-", "--json"], "{}\n");
    assert_eq!(code, 1, "{stdout}");
    let value: serde_json::Value = serde_json::from_str(&stdout).expect("json");
    assert_eq!(value["ok"], serde_json::json!(false));
}

#[test]
fn a_missing_file_still_names_its_path() {
    let missing = path("no-such-certificate.json");
    let (_, stderr, code) = bin::run(&["prove", "--check", missing.to_str().unwrap()]);
    assert_eq!(code, 1, "stderr={stderr}");
    assert!(stderr.contains("读不了"), "{stderr}");
    assert!(stderr.contains("no-such-certificate.json"), "{stderr}");
}
