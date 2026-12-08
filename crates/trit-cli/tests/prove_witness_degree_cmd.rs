//! 取值列加长之后，11 到 20 次的式子也能判完；21 次仍旧只能抽样，边界要钉住。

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

/// 12 次在取值列里（21 个值管到 20 次）：13 个点，默认预算就够，不该再说「判不了」。
#[test]
fn a_twelfth_degree_identity_is_proven_by_the_default_grid() {
    let rhs = "x^12+12*x^11+66*x^10+220*x^9+495*x^8+792*x^7+924*x^6+792*x^5+495*x^4+220*x^3+66*x^2+12*x+1";
    let (stdout, stderr, code) = run(&["prove", "--witness", "(x+1)^12", rhs]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("13 点"), "{stdout}");
    assert!(stdout.contains("完备网格"), "{stdout}");
}

/// 21 次要 22 个点，取值列到头了：如实退回抽样，退出 1，不许写证成。
#[test]
fn a_degree_past_the_spine_falls_back_to_sampling() {
    let (stdout, stderr, code) = run(&["prove", "--witness", "(x+1)^21", "(x+1)^21"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("抽样不等于证明"), "{stdout}");
    assert!(!stdout.contains("完备网格"), "撑不起就不该说网格：{stdout}");
}
