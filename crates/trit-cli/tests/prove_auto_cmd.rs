//! `trit prove` 默认后端（自动降级流水线）的集成测试。
//!
//! 流水线：`Z/nZ` 大模数预筛 → 预筛证伪就直接采信 → 预筛证成才上 `Z[x]` 整数展开 →
//! 整数展开溢出则降级为「模 n 下证成」。三条出口对应三种强度，测试要分别钉住。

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

fn scratch(name: &str) -> PathBuf {
    PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name)
}

#[test]
fn integer_identity_is_proven_by_default() {
    let (stdout, stderr, code) = run(&["prove", "(x+1)^2", "x^2+2*x+1"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("强度：整数恒等"), "{stdout}");
    assert!(stdout.contains("自动流水线"), "{stdout}");
    assert!(stdout.contains("kind=expansion"), "{stdout}");
}

#[test]
fn overflow_degrades_to_modn_with_exit_zero() {
    // (x+1)^1000 在整数上必然溢出；流水线应退回模展开并说明结论变弱。
    let (stdout, stderr, code) = run(&["prove", "(x+1)^1000", "(x+1)^1000"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("模 n 下证成"), "{stdout}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
    assert!(stdout.contains("kind=modn-expansion"), "{stdout}");
}

#[test]
fn refutation_is_carried_by_the_sieve() {
    // 六个赋值点上两侧都相等（赋值搜索找不到反例），但多项式不等——只有预筛能抓到。
    let (stdout, stderr, code) = run(&["prove", "x*(x-1)*(x+1)*(x-2)*(x+2)*(x-3)", "0"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("整数上一定不等"), "{stdout}");
    assert!(
        !stdout.contains("整数展开（自动流水线：预筛通过"),
        "{stdout}"
    );
}

#[test]
fn division_routes_to_the_integer_backend() {
    // 模展开不支持除法，流水线必须整条交给 `--int`。
    let (stdout, stderr, code) = run(&["prove", "(x^2-1)/(x-1)", "x+1"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("有理式（交叉相乘）"), "{stdout}");
    assert!(!stdout.contains("自动流水线"), "除法没有预筛：{stdout}");
}

#[test]
fn gf3_backend_is_still_reachable() {
    let (stdout, stderr, code) = run(&["prove", "--gf3", "(x+1)^2", "x^2+1"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("GF(3)[x]"), "{stdout}");
}

#[test]
fn degraded_certificate_roundtrips() {
    let cert = scratch("auto_degraded.json");
    let _ = std::fs::remove_file(&cert);
    let (stdout, stderr, code) = run(&[
        "prove",
        "(x+1)^1000",
        "(x+1)^1000",
        "--cert",
        cert.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("kind=modn-expansion"), "{stdout}");

    // 降级证书的 backend 是 modn：复核时必须连模数一起打印出来。
    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("Z/2305843009213693951Z"), "{stdout}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
}

#[test]
fn small_exponent_stays_exact() {
    // (x+1)^10 的系数远小于 i128，不该降级。
    let (stdout, stderr, code) = run(&["prove", "(x+1)^10", "(x+1)^5*(x+1)^5"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("强度：整数恒等"), "{stdout}");
}
