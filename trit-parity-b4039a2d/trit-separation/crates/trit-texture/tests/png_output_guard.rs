//! PNG 输出闸门回归：`save_png_rgba` 本身必须拒绝链接目标，`ttx-convert render`
//! 不能绕过 `output::reject_symlink` 写穿包外受害者（#844/#880/#999 同类缺口）。

#![cfg(feature = "png")]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use trit_texture::convert::{RgbaImage, rgba_to_ttx2};
use trit_texture::pngio::save_png_rgba;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-png-guard-{}-{tag}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn sample_image() -> RgbaImage {
    RgbaImage {
        width: 16,
        height: 16,
        rgba: (0..16 * 16 * 4).map(|i| (i % 251) as u8).collect(),
    }
}

fn write_render_input(root: &Path) -> PathBuf {
    let image = sample_image();
    let bytes = rgba_to_ttx2(&image.rgba, image.width, image.height).unwrap();
    let input = root.join("in.ttx");
    fs::write(&input, bytes).unwrap();
    input
}

fn run_render(input: &Path, output: &Path) -> std::process::Output {
    Command::new(env!("CARGO_BIN_EXE_ttx-convert"))
        .arg("render")
        .arg(input)
        .arg(output)
        .output()
        .unwrap()
}

#[test]
fn render_plain_output_still_works() {
    let root = scratch("plain");
    let input = write_render_input(&root);
    let output = root.join("plain.png");
    let result = run_render(&input, &output);
    assert!(result.status.success(), "正常渲染必须成功: {result:?}");
    let image = trit_texture::pngio::load_png_rgba(&output).unwrap();
    assert_eq!((image.width, image.height), (256, 256));
    fs::remove_dir_all(&root).unwrap();
}

#[test]
fn save_png_rgba_refuses_hardlink_and_keeps_victim() {
    let root = scratch("save-hardlink");
    let victim = root.join("victim.bin");
    let output = root.join("out.png");
    fs::write(&victim, b"ORIGINAL").unwrap();
    fs::hard_link(&victim, &output).unwrap();

    let err = save_png_rgba(&output, &sample_image())
        .unwrap_err()
        .to_string();
    assert!(err.contains("硬链接"), "{err}");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    fs::remove_dir_all(&root).unwrap();
}

#[test]
fn render_refuses_hardlink_output_and_keeps_victim() {
    let root = scratch("render-hardlink");
    let input = write_render_input(&root);
    let victim = root.join("victim.bin");
    let output = root.join("out.png");
    fs::write(&victim, b"ORIGINAL").unwrap();
    fs::hard_link(&victim, &output).unwrap();

    let result = run_render(&input, &output);
    assert!(!result.status.success(), "硬链接输出必须拒绝: {result:?}");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    fs::remove_dir_all(&root).unwrap();
}

#[cfg(unix)]
#[test]
fn render_refuses_symlink_output_and_keeps_victim() {
    let root = scratch("render-symlink");
    let input = write_render_input(&root);
    let victim = root.join("victim.bin");
    let output = root.join("out.png");
    fs::write(&victim, b"ORIGINAL").unwrap();
    std::os::unix::fs::symlink(&victim, &output).unwrap();

    let result = run_render(&input, &output);
    assert!(!result.status.success(), "符号链接输出必须拒绝: {result:?}");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    fs::remove_dir_all(&root).unwrap();
}
