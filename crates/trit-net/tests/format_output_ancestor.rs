//! `format encode --out` 祖先目录链接拒绝（#989）：父目录是链接时不能写到包外。

#![cfg(unix)]

use std::path::PathBuf;
use std::process::Command;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-net-989-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn symlink_parent_is_rejected_and_victim_untouched() {
    let root = scratch("symlink-parent");
    let outside = root.join("outside");
    std::fs::create_dir_all(&outside).unwrap();
    let victim = outside.join("out.trn");
    std::fs::write(&victim, b"ORIGINAL").unwrap();

    let model = root.join("model.json");
    std::fs::write(
        &model,
        r#"{"layers":[{"inputs":1,"outputs":1,"weights":[[1]],"bias":[0]}]}"#,
    )
    .unwrap();
    let link = root.join("link");
    std::os::unix::fs::symlink(&outside, &link).unwrap();

    let output = Command::new(env!("CARGO_BIN_EXE_trit-net"))
        .arg("format")
        .arg("encode")
        .arg(&model)
        .arg("--out")
        .arg(link.join("out.trn"))
        .output()
        .unwrap();

    assert!(!output.status.success(), "祖先链接必须拒绝: {output:?}");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&root).unwrap();
}
