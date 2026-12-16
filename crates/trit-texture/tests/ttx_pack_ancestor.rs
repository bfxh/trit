//! `ttx-pack` 祖先目录与 `--run-manifest` 闸门（#969）。

#![cfg(all(feature = "png", unix))]

use std::fs;
use std::path::PathBuf;
use std::process::Command;

use trit_texture::convert::RgbaImage;
use trit_texture::pngio::save_png_rgba;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-969-{}-{tag}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(dir.join("data")).unwrap();
    dir
}

fn run(
    root: &std::path::Path,
    out: &std::path::Path,
    manifest: &std::path::Path,
) -> std::process::Output {
    Command::new(env!("CARGO_BIN_EXE_ttx-pack"))
        .arg("--data")
        .arg(root.join("data"))
        .arg("--out")
        .arg(out)
        .arg("--run-manifest")
        .arg(manifest)
        .output()
        .unwrap()
}

#[test]
fn ancestor_out_and_symlink_manifest_are_rejected() {
    let root = scratch("guard");
    let image = RgbaImage {
        width: 8,
        height: 8,
        rgba: (0..8 * 8 * 4).map(|i| (i % 251) as u8).collect(),
    };
    save_png_rgba(&root.join("data/a.png"), &image).unwrap();

    let outside = root.join("outside");
    fs::create_dir_all(&outside).unwrap();
    let victim = outside.join("run-manifest.json");
    fs::write(&victim, b"ORIGINAL").unwrap();
    let link = root.join("link");
    std::os::unix::fs::symlink(&outside, &link).unwrap();

    let out = run(&root, &link.join("pack"), &root.join("ignored.json"));
    assert!(!out.status.success(), "祖先链接必须拒绝: {out:?}");
    assert!(!outside.join("pack").exists());

    let manifest = root.join("manifest.json");
    std::os::unix::fs::symlink(&victim, &manifest).unwrap();
    let out = run(&root, &root.join("out2"), &manifest);
    assert!(!out.status.success(), "清单链接必须拒绝: {out:?}");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    fs::remove_dir_all(&root).unwrap();
}
