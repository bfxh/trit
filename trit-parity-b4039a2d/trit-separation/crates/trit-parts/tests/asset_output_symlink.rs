//! `export-asset` 的 PLY 写点与 `--out` 目录必须拒绝链接（#985）。

#![cfg(all(feature = "gpu", unix))]

use std::fs;
use std::path::Path;
use std::process::{Command, Output};

const VICTIM: &[u8] = b"ORIGINAL-ASSET-VICTIM-985";

fn mesh() -> trit_parts::mesh::Mesh {
    trit_parts::mesh::Mesh {
        verts: vec![[0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [0.0, 1.0, 0.0]],
        tris: vec![[0, 1, 2]],
    }
}

fn run(out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .args([
            "export-asset",
            "--model",
            "missing.occ",
            "--scene",
            "missing",
        ])
        .arg("--out")
        .arg(out)
        .output()
        .unwrap()
}

#[test]
fn asset_ply_and_out_dir_reject_symlinks() {
    let root = std::env::temp_dir().join(format!("trit-985-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(root.join("out")).unwrap();
    fs::create_dir_all(root.join("outside")).unwrap();
    let victim = root.join("outside").join("victim.ply");
    fs::write(&victim, VICTIM).unwrap();

    let ply_link = root.join("out").join("lod-2cm.ply");
    std::os::unix::fs::symlink(&victim, &ply_link).unwrap();
    let colors = vec![Some([1u8, 2, 3]); 3];
    let err = trit_parts::mesh::write_ply_rgb(&ply_link, &mesh(), &colors).unwrap_err();
    assert!(err.contains("符号链接"), "{err}");
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);

    let dir_link = root.join("outdir");
    std::os::unix::fs::symlink(root.join("outside"), &dir_link).unwrap();
    let run_out = run(&dir_link);
    assert!(
        !run_out.status.success(),
        "目录链接必须在读输入前拒绝: {run_out:?}"
    );
    assert_eq!(fs::read_dir(root.join("outside")).unwrap().count(), 1);
    fs::remove_dir_all(&root).unwrap();
}
