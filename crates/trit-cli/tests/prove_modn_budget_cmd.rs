//! 显式 `--mod-n` 的项数预算：预估项数超限就先收口，别把内存打满再说。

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
fn explicit_modn_stops_at_the_term_budget() {
    // `(x+y+z)^40` 三变量齐次 40 次，展开是 C(42,2)=861 项，远超 10。
    let (stdout, stderr, code) = run(&[
        "prove",
        "--mod-n",
        "5",
        "--max-terms",
        "10",
        "(x+y+z)^40",
        "(x+y+z)^40",
    ]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("超过 --max-terms 10"), "{stdout}");
    assert!(stdout.contains("861"), "应报出预估项数：{stdout}");
}

#[test]
fn explicit_modn_budget_json_marks_over_budget() {
    let (stdout, stderr, code) = run(&[
        "prove",
        "--mod-n",
        "5",
        "--max-terms",
        "10",
        "-f",
        "json",
        "(x+y+z)^40",
        "(x+y+z)^40",
    ]);
    assert_eq!(code, 1, "stderr={stderr}");
    let value: serde_json::Value = serde_json::from_str(&stdout).expect("stdout 是 JSON");
    assert_eq!(value["verdict"], serde_json::json!("unknown"), "{stdout}");
    assert_eq!(
        value["reason"]["kind"],
        serde_json::json!("over-budget"),
        "{stdout}"
    );
}

#[test]
fn explicit_modn_runs_under_the_default_budget() {
    // 同一对式子，默认 60000 项预算下能判出来。
    let (stdout, stderr, code) = run(&["prove", "--mod-n", "5", "(x+y+z)^40", "(x+y+z)^40"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("证成"), "{stdout}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
}
