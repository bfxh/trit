//! `--mod-n` 的除法：交叉相乘把有理式归约成多项式恒等。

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
fn division_is_cross_multiplied() {
    // `a/b ≡ c/d` 判 `a*d ≡ c*b`：这是充分条件，证的是有理函数恒等。
    let (stdout, stderr, code) = run(&["prove", "--mod-n", "5", "(x^2-1)/(x-1)", "x+1"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("有理式（交叉相乘）"), "{stdout}");
}

#[test]
fn division_that_does_not_cancel_is_refuted() {
    let (stdout, stderr, code) = run(&["prove", "--mod-n", "5", "(x^2-1)/(x-1)", "x+2"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("证伪"), "{stdout}");
}
