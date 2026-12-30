//! `splat-render` 祖先目录链接拒绝（#992）：父目录是链接时不能写到包外。

#![cfg(all(feature = "png", unix))]

mod common;
use common::{TRANSFORMS, build_ply};

use std::path::PathBuf;
use std::process::Command;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-992-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(dir.join("scene")).unwrap();
    dir
}

#[test]
fn symlink_parent_is_rejected_and_victim_untouched() {
    let root = scratch("symlink-parent");
    let outside = root.join("outside");
    std::fs::create_dir_all(&outside).unwrap();
    let victim = outside.join("result.png");
    std::fs::write(&victim, b"ORIGINAL").unwrap();

    std::fs::write(root.join("scene/transforms.json"), TRANSFORMS).unwrap();
    std::fs::write(root.join("model.ply"), build_ply()).unwrap();
    let link = root.join("link");
    std::os::unix::fs::symlink(&outside, &link).unwrap();

    let result = Command::new(env!("CARGO_BIN_EXE_splat-render"))
        .args(["--dataset", root.join("scene").to_str().unwrap()])
        .args(["--frame", "0"])
        .args(["--ply", root.join("model.ply").to_str().unwrap()])
        .args(["--out", link.join("result.png").to_str().unwrap()])
        .output()
        .unwrap();

    assert!(!result.status.success(), "祖先链接必须拒绝: {result:?}");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&root).unwrap();
}
