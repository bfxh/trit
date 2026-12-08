//! `parts-3d mesh-tex --out` 的 PLY 必须拒绝末级与父目录链接（#991）。

#![cfg(feature = "gpu")]

use std::fs::{self, File};
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

#[cfg(unix)]
const VICTIM: &[u8] = b"ORIGINAL-MESH-TEX-PLY-991";

fn write_png(path: &Path) {
    let file = File::create(path).unwrap();
    let mut encoder = png::Encoder::new(file, 8, 8);
    encoder.set_color(png::ColorType::Rgb);
    encoder.set_depth(png::BitDepth::Eight);
    let mut writer = encoder.write_header().unwrap();
    let pixels: Vec<u8> = (0..8 * 8 * 3).map(|i| (80 + i % 170) as u8).collect();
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

fn make_scene(scene: &Path) {
    for sub in ["rgb", "seg", "depth", "meta"] {
        fs::create_dir_all(scene.join(sub)).unwrap();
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
    for f in [0usize, 1] {
        let name = format!("{f:06}");
        write_png(&scene.join("rgb").join(format!("{name}.png")));
        trit_parts::data::write_npy_i32(&scene.join("seg").join(format!("{name}.npy")), &seg, 8, 8)
            .unwrap();
        write_npy_f32(
            &scene.join("depth").join(format!("{name}.npy")),
            &vec![1.5f32; 64],
            8,
            8,
        );
        fs::write(
            scene.join("meta").join(format!("{name}.json")),
            r#"{"K":[[100.0,0.0,4.0],[0.0,100.0,4.0],[0.0,0.0,1.0]],"T_cw":[[1.0,0.0,0.0,0.0],[0.0,1.0,0.0,0.0],[0.0,0.0,1.0,0.0],[0.0,0.0,0.0,1.0]]}"#,
        )
        .unwrap();
    }
}

fn fixture(tag: &str) -> (PathBuf, PathBuf) {
    let root = std::env::temp_dir().join(format!("trit-991-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    let scene = root.join("scene");
    make_scene(&scene);
    (root, scene)
}

fn run(scene: &Path, out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .args(["mesh-tex", "--scene"])
        .arg(scene)
        .args(["--frames", "0,1", "--cell", "0.02", "--out"])
        .arg(out)
        .output()
        .unwrap()
}

#[test]
fn normal_mesh_tex_writes_ply() {
    let (root, scene) = fixture("ok");
    let out = root.join("mesh.ply");
    let run_out = run(&scene, &out);
    assert!(run_out.status.success(), "正常网格烘焙失败: {run_out:?}");
    assert!(fs::read(&out).unwrap().starts_with(b"ply"));
    fs::remove_dir_all(&root).unwrap();
}

#[cfg(unix)]
#[test]
fn mesh_tex_out_link_rejected() {
    let (root, scene) = fixture("link");
    let victim = root.join("victim.ply");
    fs::write(&victim, VICTIM).unwrap();
    let link = root.join("mesh.ply");
    std::os::unix::fs::symlink(&victim, &link).unwrap();
    let run_out = run(&scene, &link);
    assert!(
        !run_out.status.success(),
        "PLY 末级链接必须拒绝: {run_out:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);
    fs::remove_dir_all(&root).unwrap();
}
