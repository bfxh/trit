//! `splat-render` 输出硬链接拒绝：RGB/深度 PNG、PSNR JSON 与 SPLAT_DUMP
//! 都不能截断或改写包外共享 inode。

#![cfg(feature = "png")]

mod common;
use common::{TRANSFORMS, build_ply};

use std::path::{Path, PathBuf};
use std::process::{Command, Output};

const VICTIM: &[u8] = b"ORIGINAL";

fn scratch(tag: &str) -> PathBuf {
    let root = std::env::temp_dir().join(format!("trit-splat-hlink-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&root);
    std::fs::create_dir_all(root.join("scene")).unwrap();
    std::fs::write(root.join("scene/transforms.json"), TRANSFORMS).unwrap();
    std::fs::write(root.join("model.ply"), build_ply()).unwrap();
    root
}

fn linked(root: &Path, name: &str) -> (PathBuf, PathBuf) {
    let victim = root.join("victim.bin");
    std::fs::write(&victim, VICTIM).unwrap();
    let out = root.join(name);
    std::fs::hard_link(&victim, &out).unwrap();
    (victim, out)
}

fn run(root: &Path, args: &[&str]) -> Output {
    Command::new(env!("CARGO_BIN_EXE_splat-render"))
        .arg("--dataset")
        .arg(root.join("scene"))
        .args(["--frame", "0", "--ply"])
        .arg(root.join("model.ply"))
        .args(args)
        .output()
        .unwrap()
}

#[test]
fn rgb_png_hardlink_is_rejected_and_victim_untouched() {
    let root = scratch("rgb");
    let (victim, out) = linked(&root, "result.png");
    let output = run(&root, &["--out", out.to_str().unwrap()]);
    assert!(
        !output.status.success(),
        "RGB PNG 硬链接必须拒绝: {output:?}"
    );
    assert_eq!(std::fs::read(&victim).unwrap(), VICTIM);
    let _ = std::fs::remove_dir_all(&root);
}

#[test]
fn depth_png_hardlink_is_rejected_and_victim_untouched() {
    let root = scratch("depth");
    let (victim, _depth) = linked(&root, "result.depth.png");
    let out = root.join("result.png");
    let output = run(
        &root,
        &[
            "--out",
            out.to_str().unwrap(),
            "--depth",
            "--depth-max",
            "10",
        ],
    );
    assert!(
        !output.status.success(),
        "深度 PNG 硬链接必须拒绝: {output:?}"
    );
    assert_eq!(std::fs::read(&victim).unwrap(), VICTIM);
    let _ = std::fs::remove_dir_all(&root);
}

#[test]
fn psnr_json_hardlink_is_rejected_and_victim_untouched() {
    let root = scratch("psnr");
    let (victim, json) = linked(&root, "metrics.json");
    let out = root.join("result.png");
    let output = run(
        &root,
        &[
            "--out",
            out.to_str().unwrap(),
            "--psnr",
            "--psnr-json",
            json.to_str().unwrap(),
        ],
    );
    assert!(
        !output.status.success(),
        "PSNR JSON 硬链接必须拒绝: {output:?}"
    );
    assert_eq!(std::fs::read(&victim).unwrap(), VICTIM);
    let _ = std::fs::remove_dir_all(&root);
}

#[test]
fn splat_dump_hardlink_is_not_written() {
    let root = scratch("dump");
    let (victim, dump) = linked(&root, "dump.bin");
    let out = root.join("result.png");
    let output = Command::new(env!("CARGO_BIN_EXE_splat-render"))
        .env("SPLAT_DUMP", &dump)
        .arg("--dataset")
        .arg(root.join("scene"))
        .args(["--frame", "0", "--ply"])
        .arg(root.join("model.ply"))
        .arg("--out")
        .arg(&out)
        .output()
        .unwrap();
    assert!(output.status.success(), "渲染本身应成功: {output:?}");
    assert_eq!(std::fs::read(&victim).unwrap(), VICTIM);
    let _ = std::fs::remove_dir_all(&root);
}
