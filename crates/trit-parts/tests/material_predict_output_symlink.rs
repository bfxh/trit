//! `parts-3d material-predict --out` CSV 必须拒绝末级与父目录链接（#979）。

#![cfg(feature = "gpu")]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

#[cfg(unix)]
const VICTIM: &[u8] = b"ORIGINAL-MATERIAL-PREDICT-CSV-979";

fn fixture(tag: &str) -> (PathBuf, PathBuf) {
    let root = std::env::temp_dir().join(format!("trit-979-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    let scene = root.join("scene");
    fs::create_dir_all(scene.join("seg")).unwrap();
    fs::create_dir_all(scene.join("rgb")).unwrap();
    let ids: Vec<i32> = (0..64)
        .map(|i| {
            if (2..6).contains(&(i / 8)) && (2..6).contains(&(i % 8)) {
                1
            } else {
                0
            }
        })
        .collect();
    trit_parts::data::write_npy_i32(&scene.join("seg").join("000000.npy"), &ids, 8, 8).unwrap();
    trit_parts::data::write_rgb(
        &scene.join("rgb").join("000000.png"),
        8,
        8,
        &vec![0.5f32; 64 * 3],
    )
    .unwrap();
    let model = root.join("model.txt");
    let mut txt = String::new();
    for _ in 0..22 {
        txt.push_str("mu 0 0\nsd 0 1\n");
    }
    for k in 0..4 {
        for j in 0..23 {
            txt.push_str(&format!("w {k} {j} 0\n"));
        }
    }
    fs::write(&model, txt).unwrap();
    (root, model)
}
fn run(model: &Path, scene: &Path, out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .arg("material-predict")
        .arg("--model")
        .arg(model)
        .arg("--scene")
        .arg(scene)
        .arg("--min-px")
        .arg("10")
        .arg("--out")
        .arg(out)
        .output()
        .unwrap()
}
#[test]
fn normal_material_predict_writes_csv() {
    let (root, model) = fixture("ok");
    let out = root.join("predict.csv");
    let run_out = run(&model, &root.join("scene"), &out);
    assert!(run_out.status.success(), "正常预测失败: {run_out:?}");
    let csv = fs::read_to_string(&out).unwrap();
    assert!(csv.starts_with("frame,part,material,margin\n"), "{csv}");
    assert!(csv.contains("0,1,"), "{csv}");
    fs::remove_dir_all(&root).unwrap();
}

#[cfg(unix)]
#[test]
fn material_predict_out_link_rejected() {
    let (root, model) = fixture("link");
    let victim = root.join("victim.csv");
    fs::write(&victim, VICTIM).unwrap();
    let link = root.join("predict.csv");
    std::os::unix::fs::symlink(&victim, &link).unwrap();
    let run_out = run(&model, &root.join("scene"), &link);
    assert!(
        !run_out.status.success(),
        "CSV 末级链接必须拒绝: {run_out:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);
    fs::remove_dir_all(&root).unwrap();
}
