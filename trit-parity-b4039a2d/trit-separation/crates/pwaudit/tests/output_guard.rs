//! `pwaudit --out` 台账闸门：正常写可复算台账，硬链接目标拒绝且不碰受害者。

use std::path::PathBuf;
use std::process::Command;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("pwaudit-output-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

fn run(dir: &std::path::Path, out: &std::path::Path) -> std::process::Output {
    let targets = dir.join("targets.tsv");
    let dict = dir.join("dict.txt");
    std::fs::write(&targets, "id\tunknown\tdeadbeef\n").unwrap();
    std::fs::write(&dict, "password\n").unwrap();
    Command::new(env!("CARGO_BIN_EXE_pwaudit"))
        .arg("--targets")
        .arg(&targets)
        .arg("--dict")
        .arg(&dict)
        .arg("--out")
        .arg(out)
        .arg("--i-own-this")
        .arg("测试夹具，自有清单")
        .output()
        .unwrap()
}

#[test]
fn writes_regular_ledger_and_rejects_hardlink() {
    let dir = scratch("guard");
    let ledger = dir.join("audit.jsonl");
    let ok = run(&dir, &ledger);
    assert!(
        ok.status.success(),
        "正常台账应写入: {}",
        String::from_utf8_lossy(&ok.stderr)
    );
    let text = std::fs::read_to_string(&ledger).unwrap();
    assert!(text.contains("\"schema\":\"pwaudit/1\""), "{text}");
    assert!(text.contains("\"id\":\"id\""), "{text}");

    let victim = dir.join("victim.txt");
    let linked = dir.join("linked.jsonl");
    std::fs::write(&victim, b"ORIGINAL").unwrap();
    std::fs::hard_link(&victim, &linked).unwrap();
    let rejected = run(&dir, &linked);
    assert!(!rejected.status.success(), "硬链接台账必须拒绝");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&dir).unwrap();
}
