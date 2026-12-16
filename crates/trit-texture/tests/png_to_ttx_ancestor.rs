//! `png-to-ttx` 祖先目录链接拒绝（#996）：父目录是链接时不能写到包外。

#![cfg(all(feature = "png", unix))]

use std::path::PathBuf;
use std::process::Command;
use trit_texture::convert::RgbaImage;
use trit_texture::pngio::save_png_rgba;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-996-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn symlink_parent_is_rejected_and_victim_untouched() {
    let root = scratch("symlink-parent");
    let outside = root.join("outside");
    std::fs::create_dir_all(&outside).unwrap();
    let victim = outside.join("result.ttx");
    std::fs::write(&victim, b"ORIGINAL").unwrap();

    let link = root.join("link");
    std::os::unix::fs::symlink(&outside, &link).unwrap();
    let output = link.join("result.ttx");

    let input = root.join("in.png");
    let image = RgbaImage {
        width: 16,
        height: 10,
        rgba: vec![0; 16 * 10 * 4],
    };
    save_png_rgba(&input, &image).unwrap();

    let result = Command::new(env!("CARGO_BIN_EXE_ttx-convert"))
        .arg("png-to-ttx")
        .arg(&input)
        .arg(&output)
        .output()
        .unwrap();

    assert!(!result.status.success(), "祖先链接必须拒绝: {result:?}");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&root).unwrap();
}
