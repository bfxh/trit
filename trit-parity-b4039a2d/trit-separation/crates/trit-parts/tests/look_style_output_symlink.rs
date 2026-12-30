//! `parts-3d look/style --out` 必须拒绝末级与父目录链接（#968）。

#![cfg(all(feature = "gpu", unix))]

use std::fs::{self, File};
use std::path::Path;
use std::process::{Command, Output};

const VICTIM: &[u8] = b"ORIGINAL-LOOK-STYLE-VICTIM-968";

fn write_png(path: &Path) {
    let file = File::create(path).unwrap();
    let mut encoder = png::Encoder::new(file, 8, 8);
    encoder.set_color(png::ColorType::Rgb);
    encoder.set_depth(png::BitDepth::Eight);
    let mut writer = encoder.write_header().unwrap();
    let pixels: Vec<u8> = (0..8 * 8 * 3).map(|i| (i % 251) as u8).collect();
    writer.write_image_data(&pixels).unwrap();
}

fn run(args: &[&str], out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .args(args)
        .arg("--out")
        .arg(out)
        .output()
        .unwrap()
}

#[test]
fn look_and_style_reject_symlinks() {
    let root = std::env::temp_dir().join(format!("trit-968-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(root.join("out")).unwrap();
    fs::create_dir_all(root.join("outside")).unwrap();
    let input = root.join("input.png");
    write_png(&input);
    let victim = root.join("outside").join("victim.csv");
    fs::write(&victim, VICTIM).unwrap();

    let look_link = root.join("out").join("look.csv");
    std::os::unix::fs::symlink(&victim, &look_link).unwrap();
    let look_run = run(&["look", input.to_str().unwrap()], &look_link);
    assert!(
        !look_run.status.success(),
        "look 末级链接必须拒绝: {look_run:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);

    let style_link = root.join("out").join("style.csv");
    std::os::unix::fs::symlink(&victim, &style_link).unwrap();
    let style_run = run(&["style", input.to_str().unwrap()], &style_link);
    assert!(
        !style_run.status.success(),
        "style 末级链接必须拒绝: {style_run:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);

    let dir_link = root.join("outdir");
    std::os::unix::fs::symlink(root.join("outside"), &dir_link).unwrap();
    let dir_run = run(
        &["look", input.to_str().unwrap()],
        &dir_link.join("look.csv"),
    );
    assert!(!dir_run.status.success(), "父目录链接必须拒绝: {dir_run:?}");
    assert!(!root.join("outside").join("look.csv").exists());
    fs::remove_dir_all(&root).unwrap();
}
