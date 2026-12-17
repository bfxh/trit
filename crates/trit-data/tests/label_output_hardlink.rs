//! `trit-data label` 的 `label.csv` 写盘闸门：正常写出，硬链接目标拒绝且不碰受害者。

use std::path::PathBuf;
use std::process::Command;

const FIXTURE: &str = r#"{"schema":1,"task_id":"label-hardlink-fixture","model":"m","steps":[{"role":"assistant","i":0,"action":{"tool":"bash","args":{}}}],"outcome":{"verifier":"manual","passed":true,"evidence":["sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"],"final":"hello"},"cost":{"tokens_in":1,"tokens_out":1,"tool_calls":0,"ms":0}}"#;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-data-label-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

fn run(dir: &std::path::Path, out_dir: &std::path::Path) -> std::process::Output {
    let input = dir.join("input.jsonl");
    std::fs::write(&input, FIXTURE).unwrap();
    Command::new(env!("CARGO_BIN_EXE_trit-data"))
        .arg("label")
        .arg("--jsonl")
        .arg(&input)
        .arg("--out")
        .arg(out_dir)
        .output()
        .unwrap()
}

#[test]
fn label_csv_writes_regular_and_rejects_hardlink() {
    let dir = scratch("guard");
    let ok_dir = dir.join("ok");
    let output = run(&dir, &ok_dir);
    assert!(
        output.status.success(),
        "正常标注包应可写: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    let csv = std::fs::read_to_string(ok_dir.join("label.csv")).unwrap();
    assert!(csv.starts_with("id,task_id"), "{csv}");

    let bad_dir = dir.join("bad");
    std::fs::create_dir_all(&bad_dir).unwrap();
    let victim = dir.join("victim.txt");
    let linked = bad_dir.join("label.csv");
    std::fs::write(&victim, b"ORIGINAL").unwrap();
    std::fs::hard_link(&victim, &linked).unwrap();
    let rejected = run(&dir, &bad_dir);
    assert!(!rejected.status.success(), "硬链接标注 CSV 必须拒绝");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&dir).unwrap();
}
