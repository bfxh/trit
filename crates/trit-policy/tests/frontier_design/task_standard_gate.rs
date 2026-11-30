//! Machine gate for `docs/AGENT-TASK-STANDARD.md` S/S+ cards and evidence bundles.
//!
//! Split out of `frontier_design.rs` to keep each test file under the module
//! budget; the parent test file declares this module with `#[path]`.

use std::process::{Command, Output};

use super::repo_root;

fn run_python(script: &str, args: &[&str]) -> Output {
    let root = repo_root();
    let script_path = root.join(script);
    let mut last_error = None;
    for python in ["python", "python3"] {
        match Command::new(python)
            .arg(&script_path)
            .args(args)
            .current_dir(&root)
            .output()
        {
            Ok(output) => return output,
            Err(error) => last_error = Some(error),
        }
    }
    panic!(
        "无法启动 Python 跑 {script}: {}",
        last_error
            .map(|error| error.to_string())
            .unwrap_or_else(|| "unknown error".to_owned())
    );
}

fn assert_python_ok(script: &str, args: &[&str]) {
    let output = run_python(script, args);
    assert!(
        output.status.success(),
        "{script} {args:?} 失败\nstdout:\n{}\nstderr:\n{}",
        String::from_utf8_lossy(&output.stdout),
        String::from_utf8_lossy(&output.stderr)
    );
}

#[test]
fn task_card_linter_selftest_and_repo_pass() {
    assert_python_ok("scripts/task_card_lint.py", &["--selftest"]);
    assert_python_ok("scripts/task_card_lint.py", &["--root", "."]);
}

#[test]
fn task_evidence_validator_selftest_and_repo_pass() {
    assert_python_ok("tools/task_evidence.py", &["--selftest"]);
    assert_python_ok("tools/task_evidence.py", &["--all", "--root", "."]);
}
