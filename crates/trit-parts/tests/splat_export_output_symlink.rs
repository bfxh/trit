//! `splat-export` 的 PLY、派生清单与父目录链接必须拒绝（#974）。

#![cfg(feature = "gpu")]

use std::fs::{self, File};
use std::path::Path;
use std::process::{Command, Output};

const PLY_VICTIM: &[u8] = b"ORIGINAL-SPLAT-VICTIM-974";
const JSON_VICTIM: &[u8] = b"ORIGINAL-SPLAT-MANIFEST-974";

fn write_png(path: &Path) {
    let file = File::create(path).unwrap();
    let mut encoder = png::Encoder::new(file, 8, 8);
    encoder.set_color(png::ColorType::Rgb);
    encoder.set_depth(png::BitDepth::Eight);
    let mut writer = encoder.write_header().unwrap();
    let pixels: Vec<u8> = (0..8 * 8 * 3).map(|i| (i % 251) as u8).collect();
    writer.write_image_data(&pixels).unwrap();
}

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

fn make_scene(root: &Path) {
    for sub in ["rgb", "seg", "depth", "meta"] {
        fs::create_dir_all(root.join(sub)).unwrap();
    }
    let seg: Vec<i32> = (0..64)
        .map(|i| {
            if (2..6).contains(&(i / 8)) && (2..6).contains(&(i % 8)) {
                1
            } else {
                0
            }
        })
        .collect();
    let depth = vec![1.5f32; 64];
    for f in [0usize, 1] {
        let name = format!("{f:06}");
        write_png(&root.join("rgb").join(format!("{name}.png")));
        trit_parts::data::write_npy_i32(&root.join("seg").join(format!("{name}.npy")), &seg, 8, 8)
            .unwrap();
        write_npy_f32(
            &root.join("depth").join(format!("{name}.npy")),
            &depth,
            8,
            8,
        );
        fs::write(
            root.join("meta").join(format!("{name}.json")),
            r#"{"K":[[100.0,0.0,4.0],[0.0,100.0,4.0],[0.0,0.0,1.0]],"T_cw":[[1.0,0.0,0.0,0.0],[0.0,1.0,0.0,0.0],[0.0,0.0,1.0,0.0],[0.0,0.0,0.0,1.0]]}"#,
        )
        .unwrap();
    }
}

fn run(scene: &Path, out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .args(["splat-export", "--scene"])
        .arg(scene)
        .args(["--frames", "0", "--eval", "1", "--fit", "0", "--out"])
        .arg(out)
        .output()
        .unwrap()
}

#[cfg(unix)]
#[test]
fn splat_export_rejects_symlinks() {
    let root = std::env::temp_dir().join(format!("trit-974-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    let scene = root.join("scene");
    make_scene(&scene);
    fs::create_dir_all(root.join("out")).unwrap();
    fs::create_dir_all(root.join("outside")).unwrap();
    let ply_victim = root.join("outside").join("victim.ply");
    fs::write(&ply_victim, PLY_VICTIM).unwrap();
    let json_victim = root.join("outside").join("victim.json");
    fs::write(&json_victim, JSON_VICTIM).unwrap();

    let ply_link = root.join("out").join("splat.ply");
    std::os::unix::fs::symlink(&ply_victim, &ply_link).unwrap();
    let ply_run = run(&scene, &ply_link);
    assert!(!ply_run.status.success(), "PLY 链接必须拒绝: {ply_run:?}");
    assert_eq!(fs::read(&ply_victim).unwrap(), PLY_VICTIM);

    let plain = root.join("out").join("plain.ply");
    let manifest_link = root.join("out").join("plain.ply.manifest.json");
    std::os::unix::fs::symlink(&json_victim, &manifest_link).unwrap();
    let json_run = run(&scene, &plain);
    assert!(!json_run.status.success(), "清单链接必须拒绝: {json_run:?}");
    assert_eq!(fs::read(&json_victim).unwrap(), JSON_VICTIM);

    let dir_link = root.join("outdir");
    std::os::unix::fs::symlink(root.join("outside"), &dir_link).unwrap();
    let dir_run = run(&scene, &dir_link.join("plain.ply"));
    assert!(!dir_run.status.success(), "父目录链接必须拒绝: {dir_run:?}");
    assert!(!root.join("outside").join("plain.ply").exists());
    fs::remove_dir_all(&root).unwrap();
}

#[test]
fn normal_splat_export_writes_outputs() {
    let root = std::env::temp_dir().join(format!("trit-974-ok-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    let scene = root.join("scene");
    make_scene(&scene);
    fs::create_dir_all(root.join("out")).unwrap();
    let out = root.join("out").join("plain.ply");
    let run_out = run(&scene, &out);
    assert!(run_out.status.success(), "正常导出失败: {run_out:?}");
    assert!(fs::metadata(&out).unwrap().len() > 0);
    let manifest = root.join("out").join("plain.ply.manifest.json");
    assert!(fs::metadata(&manifest).unwrap().len() > 0);
    fs::remove_dir_all(&root).unwrap();
}
