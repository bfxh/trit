//! pwaudit CLI 台账输出走 fsguard：硬链接目标被拒绝且不写穿。

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};
use std::time::{SystemTime, UNIX_EPOCH};

fn scratch(tag: &str) -> PathBuf {
    let mut path = std::env::temp_dir();
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_nanos();
    path.push(format!(
        "pwaudit-output-{tag}-{}-{nanos}",
        std::process::id()
    ));
    let _ = fs::remove_dir_all(&path);
    fs::create_dir_all(&path).unwrap();
    path
}

fn run_cli(dir: &Path, out: &Path) -> Output {
    let targets = dir.join("targets.jsonl");
    let dict = dir.join("dict.txt");
    fs::write(
        &targets,
        "{\"id\":\"u1\",\"algo\":\"md5\",\"hash\":\"d41d8cd98f00b204e9800998ecf8427e\"}\n",
    )
    .unwrap();
    fs::write(&dict, "password\n").unwrap();
    Command::new(env!("CARGO_BIN_EXE_pwaudit"))
        .arg("--targets")
        .arg(&targets)
        .arg("--dict")
        .arg(&dict)
        .arg("--out")
        .arg(out)
        .arg("--i-own-this")
        .arg("test")
        .args(["--preset", "dict", "--budget-tries", "1", "--jobs", "1"])
        .output()
        .expect("运行 pwaudit")
}

#[test]
fn hardlinked_ledger_target_is_rejected() {
    let dir = scratch("hardlink");
    let victim = dir.join("victim.jsonl");
    fs::write(&victim, b"ORIGINAL").unwrap();
    let out = dir.join("out.jsonl");
    fs::hard_link(&victim, &out).unwrap();

    let output = run_cli(&dir, &out);
    assert_eq!(output.status.code(), Some(2), "{output:?}");
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert!(stderr.contains("硬链接"), "{stderr}");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    let _ = fs::remove_dir_all(dir);
}

#[test]
fn normal_run_writes_complete_ledger() {
    let dir = scratch("normal");
    let out = dir.join("out.jsonl");
    let output = run_cli(&dir, &out);
    assert!(output.status.success(), "{output:?}");
    let text = fs::read_to_string(&out).unwrap();
    let lines: Vec<&str> = text.lines().collect();
    assert_eq!(lines.len(), 2, "{text}");
    assert!(lines[0].contains("\"kind\":\"meta\""), "{text}");
    assert!(lines[1].contains("\"id\":\"u1\""), "{text}");
    let _ = fs::remove_dir_all(dir);
}
