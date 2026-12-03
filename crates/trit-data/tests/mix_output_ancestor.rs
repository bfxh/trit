//! `mix --out` 祖先目录链接拒绝（#988）：父目录是链接时不能写到包外。

#![cfg(unix)]

use std::path::{Path, PathBuf};
use std::process::Command;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-988-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn symlink_parent_is_rejected_and_victim_untouched() {
    let root = scratch("symlink-parent");
    let outside = root.join("outside/result");
    std::fs::create_dir_all(&outside).unwrap();
    let victim = outside.join("mix.json");
    std::fs::write(&victim, b"ORIGINAL").unwrap();

    let link = root.join("link");
    std::os::unix::fs::symlink(root.join("outside"), &link).unwrap();

    let input = Path::new(env!("CARGO_MANIFEST_DIR")).join("testdata/trajectories.jsonl");
    let output = Command::new(env!("CARGO_BIN_EXE_trit-data"))
        .arg("mix")
        .arg("--jsonl")
        .arg(&input)
        .arg("--total")
        .arg("3")
        .arg("--out")
        .arg(link.join("result"))
        .output()
        .unwrap();

    assert!(!output.status.success(), "祖先链接必须拒绝: {output:?}");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&root).unwrap();
}
