//! 赋值反例搜索的集成测试：不展开也能给出可手算的整数反例。

use std::path::PathBuf;
use std::process::Command;

fn trit_bin() -> PathBuf {
    if let Ok(path) = std::env::var("CARGO_BIN_EXE_trit") {
        return PathBuf::from(path);
    }
    let mut dir = std::env::current_exe().expect("current exe");
    dir.pop();
    if dir.ends_with("deps") {
        dir.pop();
    }
    dir.join(format!("trit{}", std::env::consts::EXE_SUFFIX))
}

fn scratch(name: &str) -> PathBuf {
    PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name)
}

fn run(args: &[&str]) -> (String, String, i32) {
    let output = Command::new(trit_bin())
        .args(args)
        .output()
        .expect("failed to run trit binary");
    (
        String::from_utf8_lossy(&output.stdout).to_string(),
        String::from_utf8_lossy(&output.stderr).to_string(),
        output.status.code().unwrap_or(-1),
    )
}

#[test]
fn witness_is_found_without_expanding() {
    // `x^2` 与 `x` 的差是 x(x-1)，在 x = -1 处就分开。默认流水线应在展开之前收口。
    let (stdout, stderr, code) = run(&["prove", "x^2", "x"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("整数赋值"), "{stdout}");
    assert!(stdout.contains("代入即可手算复核"), "{stdout}");
}

#[test]
fn witness_beats_the_sieve_on_large_exponents() {
    // `(x+1)^1000` 与 `(x+1)^999*(x+1)` 是同义写法；赋值搜索应当直接放过（相等），
    // 由后面的模 n 预筛接手，而不是在这里误报反例。
    let (stdout, stderr, code) = run(&["prove", "(x+1)^1000", "(x+1)^999*(x+1)"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(!stdout.contains("整数赋值"), "不应误报反例：{stdout}");
}

#[test]
fn witness_certificate_roundtrips_through_check() {
    let cert = scratch("witness_roundtrip.json");
    let _ = std::fs::remove_file(&cert);
    let (_, stderr, code) = run(&["prove", "x^2", "x", "--cert", cert.to_str().unwrap()]);
    assert_eq!(code, 2, "stderr={stderr}");
    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("整数赋值"), "{stdout}");
    assert!(stdout.contains("refuted"), "{stdout}");
}

#[test]
fn tampered_witness_point_is_rejected() {
    let cert = scratch("witness_tampered.json");
    let _ = std::fs::remove_file(&cert);
    let (_, stderr, code) = run(&["prove", "x^2", "x", "--cert", cert.to_str().unwrap()]);
    assert_eq!(code, 2, "stderr={stderr}");

    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: serde_json::Value = serde_json::from_str(&text).expect("证书是 JSON");
    // 把点改成 0：x^2 与 x 在 0 处相等，反例不再成立。
    value["counterexample"]["point"]["x"] = serde_json::json!(0);
    std::fs::write(&cert, serde_json::to_string_pretty(&value).expect("序列化")).expect("写回证书");

    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("两侧都等于"), "{stderr}");
}
