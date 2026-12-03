//! `ttx-pack --data` 目录本身是符号链接时必须拒绝（#973）。

#![cfg(all(feature = "png", unix))]

use std::fs;
use std::process::Command;

use trit_texture::convert::RgbaImage;
use trit_texture::pngio::save_png_rgba;

#[test]
fn symlink_data_dir_is_rejected() {
    let root = std::env::temp_dir().join(format!("trit-973-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    let outside = root.join("outside");
    fs::create_dir_all(&outside).unwrap();
    let image = RgbaImage {
        width: 8,
        height: 8,
        rgba: (0..8 * 8 * 4).map(|i| (i % 251) as u8).collect(),
    };
    save_png_rgba(&outside.join("secret.png"), &image).unwrap();
    let data = root.join("data");
    std::os::unix::fs::symlink(&outside, &data).unwrap();

    let listed = trit_texture::pack::list_pngs(&data);
    assert!(listed.is_err(), "目录链接必须拒绝: {listed:?}");

    let pack = root.join("pack");
    let output = Command::new(env!("CARGO_BIN_EXE_ttx-pack"))
        .arg("--data")
        .arg(&data)
        .arg("--out")
        .arg(&pack)
        .output()
        .unwrap();
    assert!(!output.status.success(), "目录链接必须拒绝: {output:?}");
    assert!(!pack.exists());
    fs::remove_dir_all(&root).unwrap();
}
