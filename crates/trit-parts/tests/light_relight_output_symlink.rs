//! `parts-3d light-relight --out` PNG 必须拒绝末级与父目录链接（#980）。

#![cfg(feature = "gpu")]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

#[cfg(unix)]
const VICTIM: &[u8] = b"ORIGINAL-LIGHT-RELIGHT-PNG-980";

fn fixture(tag: &str) -> (PathBuf, PathBuf) {
    let root = std::env::temp_dir().join(format!("trit-980-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(&root).unwrap();
    let input = root.join("in.png");
    let mut px = vec![0.0f32; 8 * 8 * 3];
    for y in 0..8 {
        for x in 0..8 {
            let i = (y * 8 + x) * 3;
            px[i] = x as f32 / 7.0;
            px[i + 1] = y as f32 / 7.0;
            px[i + 2] = 0.5;
        }
    }
    trit_parts::data::write_rgb(&input, 8, 8, &px).unwrap();
    (root, input)
}

fn run(input: &Path, out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .arg("light-relight")
        .arg(input)
        .args(["--az-deg", "30", "--out"])
        .arg(out)
        .output()
        .unwrap()
}

#[test]
fn normal_light_relight_writes_png() {
    let (root, input) = fixture("ok");
    let out = root.join("out.png");
    let run_out = run(&input, &out);
    assert!(run_out.status.success(), "正常重打光失败: {run_out:?}");
    assert!(fs::metadata(&out).unwrap().len() > 0);
    fs::remove_dir_all(&root).unwrap();
}

#[cfg(unix)]
#[test]
fn light_relight_out_link_rejected() {
    let (root, input) = fixture("link");
    let victim = root.join("victim.png");
    fs::write(&victim, VICTIM).unwrap();
    let link = root.join("out.png");
    std::os::unix::fs::symlink(&victim, &link).unwrap();
    let run_out = run(&input, &link);
    assert!(
        !run_out.status.success(),
        "PNG 末级链接必须拒绝: {run_out:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);
    fs::remove_dir_all(&root).unwrap();
}
