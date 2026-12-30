//! `parts-3d tex --out` 必须拒绝末级链接与父目录链接（#972）。

#![cfg(all(feature = "gpu", unix))]

use std::fs;
use std::path::Path;
use std::process::{Command, Output};

const VICTIM: &[u8] = b"ORIGINAL-TEX-VICTIM-972";

fn tex(out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .args(["tex", "--kind", "wood", "--size", "8", "--out"])
        .arg(out)
        .output()
        .unwrap()
}

#[test]
fn tex_rejects_file_and_parent_symlinks() {
    let root = std::env::temp_dir().join(format!("trit-972-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(root.join("out")).unwrap();
    fs::create_dir_all(root.join("outside")).unwrap();
    let victim = root.join("outside").join("victim.ppm");
    fs::write(&victim, VICTIM).unwrap();

    let file_link = root.join("out").join("tex.ppm");
    std::os::unix::fs::symlink(&victim, &file_link).unwrap();
    let file_run = tex(&file_link);
    assert!(!file_run.status.success(), "末级链接必须拒绝: {file_run:?}");
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);

    let dir_link = root.join("outdir");
    std::os::unix::fs::symlink(&root.join("outside"), &dir_link).unwrap();
    let dir_run = tex(&dir_link.join("tex.ppm"));
    assert!(!dir_run.status.success(), "父目录链接必须拒绝: {dir_run:?}");
    assert!(!root.join("outside").join("tex.ppm").exists());
    fs::remove_dir_all(&root).unwrap();
}
