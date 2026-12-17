//! `label` 输出硬链接拒绝：CSV 与 apply 生成的 jsonl 不能截断包外共享 inode。

use std::path::PathBuf;
use std::process::Command;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-data-label-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

fn fixture_record() -> &'static str {
    r#"{"schema":1,"task_id":"hardlink-fixture","model":"m","steps":[{"role":"assistant","i":0,"action":{"tool":"bash","args":{}}}],"outcome":{"verifier":"manual","passed":true,"evidence":["sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"],"final":"hello"},"cost":{"tokens_in":1,"tokens_out":1,"tool_calls":0,"ms":0}}"#
}

#[test]
fn sample_label_csv_hardlink_is_rejected_and_victim_untouched() {
    let dir = scratch("sample");
    let out_dir = dir.join("out");
    std::fs::create_dir_all(&out_dir).unwrap();
    let victim = dir.join("victim.csv");
    std::fs::write(&victim, b"ORIGINAL").unwrap();
    std::fs::hard_link(&victim, out_dir.join("label.csv")).unwrap();
    let input = dir.join("input.jsonl");
    std::fs::write(&input, fixture_record()).unwrap();

    let output = Command::new(env!("CARGO_BIN_EXE_trit-data"))
        .arg("label")
        .arg("--jsonl")
        .arg(&input)
        .arg("--sample")
        .arg("10")
        .arg("--out")
        .arg(&out_dir)
        .output()
        .unwrap();

    assert!(!output.status.success(), "硬链接 CSV 必须拒绝: {output:?}");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn apply_jsonl_hardlink_is_rejected_and_victim_untouched() {
    let dir = scratch("apply");
    let out_dir = dir.join("out");
    std::fs::create_dir_all(&out_dir).unwrap();
    let victim = dir.join("victim.jsonl");
    std::fs::write(&victim, b"ORIGINAL").unwrap();
    std::fs::hard_link(&victim, out_dir.join("model.jsonl")).unwrap();
    let csv = dir.join("label.csv");
    std::fs::write(&csv, "id,model_decision,human_decision\n0,accept,reject\n").unwrap();

    let output = Command::new(env!("CARGO_BIN_EXE_trit-data"))
        .arg("label")
        .arg("--apply")
        .arg(&csv)
        .arg("--out")
        .arg(&out_dir)
        .output()
        .unwrap();

    assert!(
        !output.status.success(),
        "硬链接 jsonl 必须拒绝: {output:?}"
    );
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&dir).unwrap();
}
