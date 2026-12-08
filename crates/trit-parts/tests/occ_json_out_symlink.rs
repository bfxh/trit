//! `parts-3d occ --json-out` 必须拒绝末级与父目录链接（#990）。

#![cfg(feature = "gpu")]

use std::fs;
use std::path::Path;
use std::process::{Command, Output};

fn write_npy_f32(path: &Path, data: &[f32], w: usize, h: usize) {
    let mut header = format!("{{'descr': '<f4', 'fortran_order': False, 'shape': ({h}, {w}), }}");
    while (10 + header.len()) % 16 != 0 {
        header.push(' ');
    }
    header.push('\n');
    let mut bytes = b"\x93NUMPY\x01\x00".to_vec();
    bytes.extend_from_slice(&(header.len() as u16).to_le_bytes());
    bytes.extend_from_slice(header.as_bytes());
    for v in data {
        bytes.extend_from_slice(&v.to_le_bytes());
    }
    fs::write(path, bytes).unwrap();
}

fn make_fixture(root: &Path) -> (std::path::PathBuf, std::path::PathBuf, std::path::PathBuf) {
    let scene_root = root.join("root").join("scene0000");
    let scenes = root.join("scenes").join("scene0000");
    for sub in ["seg", "depth", "meta"] {
        fs::create_dir_all(scene_root.join(sub)).unwrap();
    }
    fs::create_dir_all(&scenes).unwrap();
    let seg: Vec<i32> = (0..64)
        .map(|i| {
            if (2..6).contains(&(i / 8)) && (2..6).contains(&(i % 8)) {
                1
            } else {
                0
            }
        })
        .collect();
    trit_parts::data::write_npy_i32(&scene_root.join("seg").join("000000.npy"), &seg, 8, 8)
        .unwrap();
    write_npy_f32(
        &scene_root.join("depth").join("000000.npy"),
        &vec![1.5f32; 64],
        8,
        8,
    );
    fs::write(
        scene_root.join("meta").join("000000.json"),
        r#"{"K":[[100.0,0.0,4.0],[0.0,100.0,4.0],[0.0,0.0,1.0]],"T_cw":[[1.0,0.0,0.0,0.0],[0.0,1.0,0.0,0.0],[0.0,0.0,1.0,0.0],[0.0,0.0,0.0,1.0]]}"#,
    )
    .unwrap();
    fs::write(
        scenes.join("objects.json"),
        r#"[{"kind":"cube","center":[0.0,0.0,0.0],"scale":[0.1,0.1,0.1],"rot":[0.0,0.0,0.0]}]"#,
    )
    .unwrap();
    let model = root.join("model.occ");
    trit_parts::occ::Mlp::new(trit_parts::occ::FPER + 1, 4, 1)
        .unwrap()
        .save(&model)
        .unwrap();
    (root.join("root"), root.join("scenes"), model)
}

fn run(root: &Path, scenes: &Path, model: &Path, out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .args(["occ", "--root"])
        .arg(root)
        .arg("--scenes")
        .arg(scenes)
        .args([
            "--eval",
            "0",
            "--frames",
            "0",
            "--views",
            "1",
            "--cell",
            "0.05",
            "--load-model",
        ])
        .arg(model)
        .arg("--json-out")
        .arg(out)
        .output()
        .unwrap()
}

#[cfg(unix)]
#[test]
fn occ_json_out_rejects_symlinks() {
    const VICTIM: &[u8] = b"ORIGINAL-OCC-JSON-VICTIM-990";
    let root = std::env::temp_dir().join(format!("trit-990-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(root.join("outside")).unwrap();
    let (scene_root, scenes, model) = make_fixture(&root);
    let victim = root.join("outside").join("victim.json");
    fs::write(&victim, VICTIM).unwrap();

    let link = root.join("out.json");
    std::os::unix::fs::symlink(&victim, &link).unwrap();
    let link_run = run(&scene_root, &scenes, &model, &link);
    assert!(!link_run.status.success(), "末级链接必须拒绝: {link_run:?}");
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);

    let dir_link = root.join("outdir");
    std::os::unix::fs::symlink(root.join("outside"), &dir_link).unwrap();
    let dir_run = run(&scene_root, &scenes, &model, &dir_link.join("out.json"));
    assert!(!dir_run.status.success(), "父目录链接必须拒绝: {dir_run:?}");
    assert!(!root.join("outside").join("out.json").exists());
    fs::remove_dir_all(&root).unwrap();
}

#[test]
fn normal_occ_writes_json() {
    let root = std::env::temp_dir().join(format!("trit-990-ok-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(&root).unwrap();
    let (scene_root, scenes, model) = make_fixture(&root);
    let out = root.join("out.json");
    let run_out = run(&scene_root, &scenes, &model, &out);
    assert!(run_out.status.success(), "正常评测失败: {run_out:?}");
    assert!(fs::metadata(&out).unwrap().len() > 0);
    fs::remove_dir_all(&root).unwrap();
}
