//! `--witness-points`：点数预算由命令行点名给，覆盖 `--witness-deep` 那一档。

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

/// 六变量 11 次的两种写法要 `12^6 = 2985984` 点：默认 `2^16` 和 `--witness-deep` 的 `6^8`
/// 都装不下，点名给 300 万点就判完。
#[test]
fn the_point_budget_knob_decides_beyond_the_deep_tier() {
    let (left, right) = ("(x+y+z+w+u+v)^11", "(v+u+w+z+y+x)^11");
    let (_, _, code) = run(&["prove", "--witness", left, right]);
    assert_eq!(code, 1, "默认预算装不下 12^6，只能抽样");
    let (stdout, stderr, code) = run(&[
        "prove",
        "--witness",
        "--witness-points",
        "3000000",
        left,
        right,
    ]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("2985984 点"), "{stdout}");
}

/// 不给 `--witness` 就点名预算：clap 直接拒，退出 2。
#[test]
fn the_knob_requires_the_witness_backend() {
    let (_, stderr, code) = run(&["prove", "--witness-points", "3000000", "x^2", "x^2"]);
    assert_eq!(code, 2, "stderr={stderr}");
}
