//! `ttx-to-png` 祖先目录链接拒绝（#987）：父目录是链接时不能写到包外。

#![cfg(all(feature = "png", unix))]

use std::path::PathBuf;
use std::process::Command;
use trit_texture::convert::{RgbaImage, rgba_to_ttx2};

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-987-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn symlink_parent_is_rejected_and_victim_untouched() {
    let root = scratch("symlink-parent");
    let outside = root.join("outside");
    std::fs::create_dir_all(&outside).unwrap();
    let victim = outside.join("result.png");
    std::fs::write(&victim, b"ORIGINAL").unwrap();

    let link = root.join("link");
    std::os::unix::fs::symlink(&outside, &link).unwrap();
    let output = link.join("result.png");

    let input = root.join("in.ttx");
    let image = RgbaImage {
        width: 16,
        height: 16,
        rgba: vec![0; 16 * 16 * 4],
    };
    let bytes = rgba_to_ttx2(&image.rgba, image.width, image.height).unwrap();
    std::fs::write(&input, bytes).unwrap();

    let result = Command::new(env!("CARGO_BIN_EXE_ttx-convert"))
        .arg("ttx-to-png")
        .arg(&input)
        .arg(&output)
        .output()
        .unwrap();

    assert!(!result.status.success(), "祖先链接必须拒绝: {result:?}");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&root).unwrap();
}
