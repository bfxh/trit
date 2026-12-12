//! `parts-3d obs-split` 使用的 `mesh::write_ply` 必须拒绝末级与父目录链接（#983）。

#![cfg(unix)]

use std::fs;
use std::path::Path;

const VICTIM: &[u8] = b"ORIGINAL-OBS-SPLIT-VICTIM-983";

fn mesh() -> trit_parts::mesh::Mesh {
    trit_parts::mesh::Mesh {
        verts: vec![[0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [0.0, 1.0, 0.0]],
        tris: vec![[0, 1, 2]],
    }
}

#[test]
fn mesh_write_ply_rejects_symlinks() {
    let root = std::env::temp_dir().join(format!("trit-983-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(root.join("out")).unwrap();
    fs::create_dir_all(root.join("outside")).unwrap();
    let victim = root.join("outside").join("victim.ply");
    fs::write(&victim, VICTIM).unwrap();

    let file_link = root.join("out").join("mesh.seen.ply");
    std::os::unix::fs::symlink(&victim, &file_link).unwrap();
    let file_err = trit_parts::mesh::write_ply(&file_link, &mesh()).unwrap_err();
    assert!(file_err.contains("符号链接"), "{file_err}");
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);

    let dir_link = root.join("outdir");
    std::os::unix::fs::symlink(root.join("outside"), &dir_link).unwrap();
    let dir_err =
        trit_parts::mesh::write_ply(&Path::new(&dir_link).join("mesh.unseen.ply"), &mesh())
            .unwrap_err();
    assert!(dir_err.contains("符号链接"), "{dir_err}");
    assert!(!root.join("outside").join("mesh.unseen.ply").exists());
    fs::remove_dir_all(&root).unwrap();
}
