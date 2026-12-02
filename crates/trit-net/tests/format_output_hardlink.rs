//! `format encode --out` 硬链接拒绝（#999）：输出不能截断包外共享 inode。

use std::path::PathBuf;
use std::process::Command;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-net-999-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn hardlink_output_is_rejected_and_victim_untouched() {
    let dir = scratch("hardlink");
    let model = dir.join("model.json");
    let victim = dir.join("victim.bin");
    let out = dir.join("out.bin");
    std::fs::write(
        &model,
        r#"{"layers":[{"inputs":1,"outputs":1,"weights":[[1]],"bias":[0]}]}"#,
    )
    .unwrap();
    std::fs::write(&victim, b"ORIGINAL").unwrap();
    std::fs::hard_link(&victim, &out).unwrap();

    let output = Command::new(env!("CARGO_BIN_EXE_trit-net"))
        .arg("format")
        .arg("encode")
        .arg(&model)
        .arg("--out")
        .arg(&out)
        .output()
        .unwrap();

    assert!(!output.status.success(), "硬链接输出必须拒绝: {output:?}");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&dir).unwrap();
}
