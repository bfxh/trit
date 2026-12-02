//! `lang --out` 硬链接拒绝（#999）：`languages.jsonl` 不能截断包外共享 inode。

use std::path::PathBuf;
use std::process::Command;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-data-999-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn hardlink_output_is_rejected_and_victim_untouched() {
    let dir = scratch("hardlink");
    let out_dir = dir.join("out");
    std::fs::create_dir_all(&out_dir).unwrap();
    let victim = dir.join("victim.jsonl");
    let out = out_dir.join("languages.jsonl");
    std::fs::write(&victim, b"ORIGINAL").unwrap();
    std::fs::hard_link(&victim, &out).unwrap();

    let input = dir.join("input.jsonl");
    std::fs::write(
        &input,
        r#"{"schema":1,"task_id":"hardlink-fixture","model":"m","steps":[{"role":"assistant","i":0,"action":{"tool":"bash","args":{}}}],"outcome":{"verifier":"manual","passed":true,"evidence":["sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"],"final":"hello"},"cost":{"tokens_in":1,"tokens_out":1,"tool_calls":0,"ms":0}}"#,
    )
    .unwrap();

    let output = Command::new(env!("CARGO_BIN_EXE_trit-data"))
        .arg("lang")
        .arg("--jsonl")
        .arg(&input)
        .arg("--out")
        .arg(&out_dir)
        .output()
        .unwrap();

    assert!(!output.status.success(), "硬链接输出必须拒绝: {output:?}");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&dir).unwrap();
}
