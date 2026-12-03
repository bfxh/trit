//! `write_ply`（`parts-3d cloud` 等共用）必须拒绝末级与父目录链接（#976）。

#![cfg(unix)]

use std::collections::BTreeMap;
use std::fs;
use std::path::Path;

const VICTIM: &[u8] = b"ORIGINAL-CLOUD-PLY-VICTIM-976";

fn parts() -> BTreeMap<u32, Vec<[f32; 3]>> {
    BTreeMap::from([(1, vec![[0.0, 0.0, 0.0]])])
}

#[test]
fn write_ply_rejects_symlinks() {
    let root = std::env::temp_dir().join(format!("trit-976-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(root.join("out")).unwrap();
    fs::create_dir_all(root.join("outside")).unwrap();
    let victim = root.join("outside").join("victim.ply");
    fs::write(&victim, VICTIM).unwrap();

    let file_link = root.join("out").join("cloud.ply");
    std::os::unix::fs::symlink(&victim, &file_link).unwrap();
    let file_err = trit_parts::geo::write_ply(&file_link, &parts()).unwrap_err();
    assert!(file_err.to_string().contains("符号链接"), "{file_err}");
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);

    let dir_link = root.join("outdir");
    std::os::unix::fs::symlink(root.join("outside"), &dir_link).unwrap();
    let dir_err =
        trit_parts::geo::write_ply(Path::new(&dir_link.join("cloud.ply")), &parts()).unwrap_err();
    assert!(dir_err.to_string().contains("符号链接"), "{dir_err}");
    assert!(!root.join("outside").join("cloud.ply").exists());
    fs::remove_dir_all(&root).unwrap();
}
