//! 项数预算的集成测试：超预算时拒绝展开，而不是吃满内存再崩。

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

#[test]
fn int_backend_refuses_over_budget() {
    // (x+y+z)^40 展开 861 项；预算压到 100 就必须在展开前拒绝。
    let (stdout, stderr, code) = run(&[
        "prove",
        "--int",
        "--max-terms",
        "100",
        "(x+y+z)^40",
        "(x+y+z)^40",
    ]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("--max-terms 100"), "{stdout}");
    assert!(stdout.contains("判不了"), "{stdout}");
}

#[test]
fn auto_pipeline_degrades_instead_of_failing() {
    // 自动流水线遇到预算超限不退出 1：预筛已经证成，结论降级成「模 n 下证成」。
    let (stdout, stderr, code) = run(&["prove", "--max-terms", "100", "(x+y+z)^40", "(x+y+z)^40"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("模 n 下证成"), "{stdout}");
    assert!(stdout.contains("超过 --max-terms 100"), "{stdout}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
}

#[test]
fn modest_budget_still_expands() {
    // 861 项在默认预算 20000 之内；这条同时说明预算不是一律拒。
    let (stdout, stderr, code) = run(&["prove", "--int", "(x+y+z)^40", "(x+y+z)^40"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("861 项"), "{stdout}");
    assert!(stdout.contains("证成"), "{stdout}");
}
