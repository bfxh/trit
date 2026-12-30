//! `parts-3d material-fit --out` 模型必须拒绝末级与父目录链接（#978）。

#![cfg(feature = "gpu")]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

#[cfg(unix)]
const VICTIM: &[u8] = b"ORIGINAL-MATERIAL-FIT-MODEL-978";

fn fixture(tag: &str) -> (PathBuf, PathBuf) {
    let root = std::env::temp_dir().join(format!("trit-978-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(&root).unwrap();
    let csv = root.join("data.csv");
    let mut txt = String::from("scene,frame,part,material");
    for _ in 0..22 {
        txt.push_str(",f");
    }
    txt.push('\n');
    for (scene, frame, mat) in [
        ("s0", "0", "metal"),
        ("s1", "0", "wood"),
        ("s1", "1", "wood"),
    ] {
        txt.push_str(&format!("{scene},{frame},1,{mat}"));
        for j in 0..22 {
            txt.push_str(&format!(",{}", j as f32 / 10.0));
        }
        txt.push('\n');
    }
    fs::write(&csv, txt).unwrap();
    (root, csv)
}

fn run(csv: &Path, out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .arg("material-fit")
        .arg("--csv")
        .arg(csv)
        .args(["--holdout-every", "2", "--lambda", "1"])
        .arg("--out")
        .arg(out)
        .output()
        .unwrap()
}
#[test]
fn normal_material_fit_writes_model() {
    let (root, csv) = fixture("ok");
    let out = root.join("model.txt");
    let run_out = run(&csv, &out);
    assert!(run_out.status.success(), "正常拟合失败: {run_out:?}");
    assert!(fs::read_to_string(&out).unwrap().contains("mu "));
    fs::remove_dir_all(&root).unwrap();
}

#[cfg(unix)]
#[test]
fn material_fit_out_link_rejected() {
    let (root, csv) = fixture("link");
    let victim = root.join("victim.txt");
    fs::write(&victim, VICTIM).unwrap();
    let link = root.join("model.txt");
    std::os::unix::fs::symlink(&victim, &link).unwrap();
    let run_out = run(&csv, &link);
    assert!(
        !run_out.status.success(),
        "模型末级链接必须拒绝: {run_out:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);
    fs::remove_dir_all(&root).unwrap();
}
