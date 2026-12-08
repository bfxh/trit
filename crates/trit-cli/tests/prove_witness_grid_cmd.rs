//! 完备网格：次数撑得起就判完，撑不起仍只报抽样；网格证书可复核、可被篡改打红。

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

/// `(x+1)^2` 的次数是 2，三个点定住一个 2 次单变量：网格跑完就是证成，不再是「判不了」。
#[test]
fn explicit_witness_proves_a_grid_it_can_exhaust() {
    let (stdout, stderr, code) = run(&["prove", "--witness", "(x+1)^2", "x^2+2*x+1"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("完备网格"), "{stdout}");
    assert!(stdout.contains("强度：有理函数恒等"), "{stdout}");
}

/// 第五个变量 `u` 的次数是 3：网格边长跟着次数走，`u = 2` 这个反例默认就能碰到。
#[test]
fn the_fifth_variable_is_refuted_by_default() {
    let sum = "(x+y+z+w+u+v+p+q)^2";
    let (stdout, stderr, code) = run(&["prove", "--witness", sum, "(x+y+z+w+u+v+p+q)^2+(u^3-u)"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("u = 2"), "{stdout}");
}

/// `(x+y+z+w+u)^9` 的两种写法要 `10^5` 点，默认预算装不下；`--witness-deep` 放到 `6^8` 就能判完。
#[test]
fn deep_budget_decides_what_the_default_cannot() {
    let (left, right) = ("(x+y+z+w+u)^9", "(w+z+y+x+u)^9");
    let (_, _, code) = run(&["prove", "--witness", left, right]);
    assert_eq!(code, 1, "默认预算 65536 点装不下 10 万点");
    let (stdout, stderr, code) = run(&["prove", "--witness", "--witness-deep", left, right]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("完备网格"), "{stdout}");
}

/// 网格证书只记次数和点数，复核时次数从源码重算——把它改小就该被打红。
#[test]
fn grid_certificate_roundtrips_and_rejects_tampering() {
    let cert = scratch("witness_grid.json");
    let _ = std::fs::remove_file(&cert);
    let path = cert.to_str().unwrap();
    let (_, stderr, code) = run(&["prove", "--witness", "(x+1)^2", "x^2+2*x+1", "--cert", path]);
    assert_eq!(code, 0, "stderr={stderr}");
    let (stdout, stderr, code) = run(&["prove", "--check", path]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("proven"), "{stdout}");

    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: serde_json::Value = serde_json::from_str(&text).expect("证书是 JSON");
    value["certificate"]["degs"][0] = serde_json::json!(1);
    std::fs::write(&cert, serde_json::to_string_pretty(&value).expect("序列化")).expect("写回");
    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("次数"), "{stderr}");
}
