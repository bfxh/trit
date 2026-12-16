//! `parts-3d occ --run-manifest` 必须拒绝末级与父目录链接（#994）。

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

fn run(root: &Path, scenes: &Path, model: &Path, save: &Path, manifest: &Path) -> Output {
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
        .arg("--save-model")
        .arg(save)
        .arg("--run-manifest")
        .arg(manifest)
        .output()
        .unwrap()
}

#[test]
fn normal_run_manifest_written() {
    let root = std::env::temp_dir().join(format!("trit-994-ok-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(&root).unwrap();
    let (scene_root, scenes, model) = make_fixture(&root);
    let save = root.join("saved.occ");
    let manifest = root.join("run.json");
    let run_out = run(&scene_root, &scenes, &model, &save, &manifest);
    assert!(run_out.status.success(), "正常清单失败: {run_out:?}");
    let txt = fs::read_to_string(&manifest).unwrap();
    assert!(txt.contains("\"kind\": \"extract-occupancy\""), "{txt}");
    fs::remove_dir_all(&root).unwrap();
}

#[cfg(unix)]
#[test]
fn run_manifest_link_rejected() {
    const VICTIM: &[u8] = b"ORIGINAL-OCC-RUN-MANIFEST-994";
    let root = std::env::temp_dir().join(format!("trit-994-link-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(root.join("outside")).unwrap();
    let (scene_root, scenes, model) = make_fixture(&root);
    let save = root.join("saved.occ");
    let victim = root.join("outside").join("victim.json");
    fs::write(&victim, VICTIM).unwrap();
    let link = root.join("run.json");
    std::os::unix::fs::symlink(&victim, &link).unwrap();
    let run_out = run(&scene_root, &scenes, &model, &save, &link);
    assert!(
        !run_out.status.success(),
        "清单末级链接必须拒绝: {run_out:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);
    fs::remove_dir_all(&root).unwrap();
}
