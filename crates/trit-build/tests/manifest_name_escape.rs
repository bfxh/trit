//! 并行清单的 `name` 不得把产物写出 `--out`。

use std::process::Command;

#[test]
fn traversal_job_name_is_rejected() {
    let root = std::env::temp_dir().join(format!("trit-build-name-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&root);
    let work = root.join("work");
    let out = work.join("out");
    std::fs::create_dir_all(&out).unwrap();
    std::fs::write(work.join("ok.tri"), "(a & b) | c\n").unwrap();
    std::fs::write(
        work.join("jobs.json"),
        "{\"jobs\":[{\"name\":\"../../escape\",\"kind\":\"ternary\",\"source\":\"ok.tri\"}]}",
    )
    .unwrap();
    let escaped = work.join("escape");
    let result = Command::new(env!("CARGO_BIN_EXE_trit-build"))
        .args(["--manifest", "jobs.json", "--out", "out", "--jobs", "1"])
        .current_dir(&work)
        .output()
        .unwrap();
    assert!(!result.status.success(), "越界 name 必须被拒绝");
    assert!(!escaped.exists(), "不得写出 --out 目录");
    let _ = std::fs::remove_dir_all(&root);
}
