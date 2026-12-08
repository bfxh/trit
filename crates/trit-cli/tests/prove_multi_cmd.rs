//! `trit prove --int` 的多变量集成测试：`Z[x,y,z]` 后端。
//!
//! 与 `prove_int_cmd.rs` 分开：单变量的 100 行已经贴着台账上限，而多变量
//! 引入的是另一类问题（交叉项、变量集合、有限域后端的边界），值得独立一组。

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
fn two_variables_expand_with_cross_terms() {
    let (stdout, stderr, code) = run(&["prove", "--int", "(x+y)^2", "x^2+2*x*y+y^2"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("Z[x,y]"), "{stdout}");
    assert!(stdout.contains("x^2 + 2*x*y + y^2"), "{stdout}");
}

#[test]
fn three_variables_expand() {
    let (stdout, stderr, code) = run(&[
        "prove",
        "--int",
        "(x+y+z)^2",
        "x^2+y^2+z^2+2*x*y+2*x*z+2*y*z",
    ]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("Z[x,y,z]"), "{stdout}");
    // 六个交叉项之后仍要报总项数，证明比较的是整张系数表而不是前缀。
    assert!(stdout.contains("6 项"), "{stdout}");
}

#[test]
fn missing_cross_term_is_refuted() {
    // (x+y)^2 与 x^2+y^2 只差 x*y 这一项：多变量下的反例必须报到项上。
    let (stdout, stderr, code) = run(&["prove", "--int", "(x+y)^2", "x^2+y^2"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("x*y 项的系数"), "{stdout}");
    assert!(stdout.contains("左 = 2"), "{stdout}");
    assert!(stdout.contains("右 = 0"), "{stdout}");
}

#[test]
fn gf3_backend_rejects_second_variable() {
    // 多变量只做了 Z 后端：有限域后端遇到 y 必须明说，而不是把 y 当常数。
    let (stdout, stderr, code) = run(&["prove", "--gf3", "x+y", "y+x"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("只支持单变量"), "{stderr}");
    assert!(stderr.contains('y'), "{stderr}");
}
