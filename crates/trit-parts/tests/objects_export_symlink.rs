//! `export-objects` 的目录、对象 PLY 与总清单必须拒绝链接（#981）。

#![cfg(all(feature = "gpu", unix))]

use std::fs;
use std::path::Path;
use std::process::{Command, Output};

const VICTIM: &[u8] = b"ORIGINAL-OBJECTS-VICTIM-981";

fn splat() -> trit_parts::splat::Splat {
    trit_parts::splat::Splat {
        pos: [0.0; 3],
        scale: 0.01,
        color: [0.5; 3],
        alpha: 0.5,
    }
}

fn run(out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .args(["export-objects", "--scene", "missing"])
        .arg("--out")
        .arg(out)
        .output()
        .unwrap()
}

#[test]
fn objects_export_rejects_symlinks() {
    let root = std::env::temp_dir().join(format!("trit-981-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(root.join("out")).unwrap();
    fs::create_dir_all(root.join("outside")).unwrap();
    let victim = root.join("outside").join("victim.ply");
    fs::write(&victim, VICTIM).unwrap();

    let ply_link = root.join("out").join("obj-1.ply");
    std::os::unix::fs::symlink(&victim, &ply_link).unwrap();
    let err = trit_parts::splat::write_ply_3dgs(&ply_link, &[splat()]).unwrap_err();
    assert!(err.contains("符号链接"), "{err}");
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);

    let dir_link = root.join("outdir");
    std::os::unix::fs::symlink(root.join("outside"), &dir_link).unwrap();
    let out_run = run(&dir_link);
    assert!(
        !out_run.status.success(),
        "目录链接必须在读场景前拒绝: {out_run:?}"
    );
    assert_eq!(fs::read_dir(root.join("outside")).unwrap().count(), 1);
    fs::remove_dir_all(&root).unwrap();
}
