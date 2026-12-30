//! `parts-3d material-cnn --out` 必须拒绝末级与父目录链接（#984）。

#![cfg(feature = "gpu")]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

#[cfg(unix)]
const VICTIM: &[u8] = b"ORIGINAL-MATERIAL-CNN-MODEL-984";

fn scene(root: &Path, name: &str) -> PathBuf {
    let dir = root.join("renders").join(name);
    fs::create_dir_all(dir.join("seg")).unwrap();
    fs::create_dir_all(dir.join("rgb")).unwrap();
    let ids: Vec<i32> = (0..64)
        .map(|i| {
            if (2..6).contains(&(i / 8)) && (2..6).contains(&(i % 8)) {
                1
            } else {
                0
            }
        })
        .collect();
    trit_parts::data::write_npy_i32(&dir.join("seg").join("000000.npy"), &ids, 8, 8).unwrap();
    trit_parts::data::write_rgb(
        &dir.join("rgb").join("000000.png"),
        8,
        8,
        &vec![0.5f32; 64 * 3],
    )
    .unwrap();
    fs::write(
        dir.join("manifest.json"),
        r#"{"pass_index":1,"material":"wood"}"#,
    )
    .unwrap();
    dir
}

fn run(root: &Path, out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .arg("material-cnn")
        .arg("--renders")
        .arg(root.join("renders"))
        .arg("--holdout-every")
        .arg("2")
        .args([
            "--epochs",
            "1",
            "--frames-per-scene",
            "1",
            "--min-px",
            "10",
            "--hidden",
            "2",
        ])
        .arg("--out")
        .arg(out)
        .output()
        .unwrap()
}

fn fixture(tag: &str) -> PathBuf {
    let root = std::env::temp_dir().join(format!("trit-984-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(&root).unwrap();
    scene(&root, "scene0000");
    scene(&root, "scene0001");
    root
}

#[test]
fn normal_material_cnn_writes_model() {
    let root = fixture("ok");
    let out = root.join("model.mcn");
    let run_out = run(&root, &out);
    assert!(run_out.status.success(), "正常训练失败: {run_out:?}");
    assert!(fs::read(&out).unwrap().starts_with(b"MCN1"));
    fs::remove_dir_all(&root).unwrap();
}

#[cfg(unix)]
#[test]
fn material_cnn_out_link_rejected() {
    let root = fixture("link");
    let victim = root.join("victim.mcn");
    fs::write(&victim, VICTIM).unwrap();
    let link = root.join("model.mcn");
    std::os::unix::fs::symlink(&victim, &link).unwrap();
    let run_out = run(&root, &link);
    assert!(
        !run_out.status.success(),
        "模型末级链接必须拒绝: {run_out:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);
    fs::remove_dir_all(&root).unwrap();
}
