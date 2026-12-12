//! `parts-3d material-data --out` 必须拒绝末级与父目录链接（#977）。

#![cfg(all(feature = "gpu", unix))]

use std::fs::{self, File};
use std::path::Path;
use std::process::{Command, Output};

const VICTIM: &[u8] = b"ORIGINAL-MATERIAL-DATA-VICTIM-977";

fn write_png(path: &Path) {
    let file = File::create(path).unwrap();
    let mut encoder = png::Encoder::new(file, 8, 8);
    encoder.set_color(png::ColorType::Rgb);
    encoder.set_depth(png::BitDepth::Eight);
    let mut writer = encoder.write_header().unwrap();
    let pixels: Vec<u8> = (0..8 * 8 * 3).map(|i| (i % 251) as u8).collect();
    writer.write_image_data(&pixels).unwrap();
}

fn run(scene: &Path, out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .args(["material-data", "--scene"])
        .arg(scene)
        .args(["--frames", "0", "--min-px", "1", "--out"])
        .arg(out)
        .output()
        .unwrap()
}

fn make_scene(root: &Path) {
    fs::create_dir_all(root.join("rgb")).unwrap();
    fs::create_dir_all(root.join("seg")).unwrap();
    fs::write(
        root.join("manifest.json"),
        r#"{"pass_index":1,"material":"wood"}"#,
    )
    .unwrap();
    write_png(&root.join("rgb").join("000000.png"));
    trit_parts::data::write_npy_i32(&root.join("seg").join("000000.npy"), &[0; 64], 8, 8).unwrap();
}

#[test]
fn material_data_rejects_symlinks() {
    let root = std::env::temp_dir().join(format!("trit-977-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    let scene = root.join("scene");
    fs::create_dir_all(&root).unwrap();
    make_scene(&scene);
    fs::create_dir_all(root.join("out")).unwrap();
    fs::create_dir_all(root.join("outside")).unwrap();
    let victim = root.join("outside").join("victim.csv");
    fs::write(&victim, VICTIM).unwrap();

    let file_link = root.join("out").join("materials.csv");
    std::os::unix::fs::symlink(&victim, &file_link).unwrap();
    let file_run = run(&scene, &file_link);
    assert!(!file_run.status.success(), "末级链接必须拒绝: {file_run:?}");
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);

    let dir_link = root.join("outdir");
    std::os::unix::fs::symlink(root.join("outside"), &dir_link).unwrap();
    let dir_run = run(&scene, &dir_link.join("materials.csv"));
    assert!(!dir_run.status.success(), "父目录链接必须拒绝: {dir_run:?}");
    assert!(!root.join("outside").join("materials.csv").exists());
    fs::remove_dir_all(&root).unwrap();
}
