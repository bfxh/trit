//! `mesh-tex --obj` 的 OBJ/MTL 必须拒绝链接与非普通文件（#1133）。
//!
//! `uv::write_obj` 一次写两个文件：`<out>.obj` 与同 stem 的 `<out>.mtl`。
//! 两者都在写前过 `trit_fsguard::reject_output`，否则可跟随符号链接覆盖包外文件。

#![cfg(feature = "gpu")]

use std::fs::{self, File};
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

const VICTIM: &[u8] = b"ORIGINAL-MESH-TEX-OBJ-1133";

fn write_png(path: &Path) {
    let file = File::create(path).unwrap();
    let mut encoder = png::Encoder::new(file, 8, 8);
    encoder.set_color(png::ColorType::Rgb);
    encoder.set_depth(png::BitDepth::Eight);
    let mut writer = encoder.write_header().unwrap();
    let pixels: Vec<u8> = (0..8 * 8 * 3).map(|i| (60 + i % 190) as u8).collect();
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

fn fixture(tag: &str) -> (PathBuf, PathBuf, PathBuf) {
    let root = std::env::temp_dir().join(format!("trit-1133-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    let scene = root.join("scene");
    make_scene(&scene);
    let tex = root.join("tex.png");
    write_png(&tex);
    (root, scene, tex)
}

fn run(scene: &Path, tex: &Path, obj: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .args(["mesh-tex", "--scene"])
        .arg(scene)
        .args(["--frames", "0,1", "--cell", "0.02", "--tex"])
        .arg(tex)
        .arg("--out")
        .arg(obj.with_extension("ply"))
        .arg("--obj")
        .arg(obj)
        .output()
        .unwrap()
}

fn mtl_of(obj: &Path) -> PathBuf {
    obj.with_file_name(format!(
        "{}.mtl",
        obj.file_stem().and_then(|s| s.to_str()).unwrap_or("mesh")
    ))
}

#[test]
fn normal_obj_writes_obj_and_mtl() {
    let (root, scene, tex) = fixture("ok");
    let obj = root.join("mesh.obj");
    let run_out = run(&scene, &tex, &obj);
    assert!(run_out.status.success(), "正常 OBJ 导出失败: {run_out:?}");
    assert!(fs::read_to_string(&obj).unwrap().starts_with("mtllib "));
    assert!(fs::metadata(mtl_of(&obj)).unwrap().len() > 0, "MTL 应写出");
    fs::remove_dir_all(&root).unwrap();
}

/// OBJ 目标是目录：写前拒绝，MTL 不得出现（跨平台，不依赖符号链接权限）。
#[test]
fn obj_target_dir_rejected() {
    let (root, scene, tex) = fixture("dir");
    let obj = root.join("mesh.obj");
    fs::create_dir_all(&obj).unwrap();
    let run_out = run(&scene, &tex, &obj);
    assert!(
        !run_out.status.success(),
        "OBJ 目标是目录必须拒绝: {run_out:?}"
    );
    assert!(obj.is_dir(), "冲突目标必须保持原状");
    assert!(!mtl_of(&obj).exists(), "OBJ 被拒后不得再写 MTL");
    fs::remove_dir_all(&root).unwrap();
}

/// OBJ 目标是硬链接：写穿会截断受害者。硬链接计数在 Unix / Windows 都查得到，
/// 因此这条在 Windows 会话里也真跑真断言（不依赖符号链接权限）。
#[test]
fn obj_hardlink_rejected() {
    let (root, scene, tex) = fixture("hlink");
    let victim = root.join("victim.obj");
    fs::write(&victim, VICTIM).unwrap();
    let obj = root.join("mesh.obj");
    fs::hard_link(&victim, &obj).unwrap();
    let run_out = run(&scene, &tex, &obj);
    assert!(!run_out.status.success(), "OBJ 硬链接必须拒绝: {run_out:?}");
    assert_eq!(fs::read(&victim).unwrap(), VICTIM, "受害者不得被截断");
    assert!(!mtl_of(&obj).exists(), "OBJ 被拒后不得再写 MTL");
    fs::remove_dir_all(&root).unwrap();
}

/// MTL 目标是硬链接：OBJ 写完后 MTL 必须被拒，整条命令以失败退出。
#[test]
fn mtl_hardlink_rejected() {
    let (root, scene, tex) = fixture("hlink-mtl");
    let victim = root.join("victim.mtl");
    fs::write(&victim, VICTIM).unwrap();
    let obj = root.join("mesh.obj");
    fs::hard_link(&victim, mtl_of(&obj)).unwrap();
    let run_out = run(&scene, &tex, &obj);
    assert!(
        !run_out.status.success(),
        "MTL 硬链接必须整体失败: {run_out:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM, "受害者不得被写");
    fs::remove_dir_all(&root).unwrap();
}

#[cfg(unix)]
#[test]
fn obj_link_rejected() {
    let (root, scene, tex) = fixture("link");
    let victim = root.join("victim.obj");
    fs::write(&victim, VICTIM).unwrap();
    let obj = root.join("mesh.obj");
    std::os::unix::fs::symlink(&victim, &obj).unwrap();
    let run_out = run(&scene, &tex, &obj);
    assert!(
        !run_out.status.success(),
        "OBJ 末级链接必须拒绝: {run_out:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);
    assert!(!mtl_of(&obj).exists(), "OBJ 被拒后不得再写 MTL");
    fs::remove_dir_all(&root).unwrap();
}

#[cfg(unix)]
#[test]
fn mtl_link_rejected() {
    let (root, scene, tex) = fixture("mtl");
    let victim = root.join("victim.mtl");
    fs::write(&victim, VICTIM).unwrap();
    let obj = root.join("mesh.obj");
    std::os::unix::fs::symlink(&victim, mtl_of(&obj)).unwrap();
    let run_out = run(&scene, &tex, &obj);
    assert!(
        !run_out.status.success(),
        "MTL 链接必须整体失败: {run_out:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM, "受害者不得被写");
    fs::remove_dir_all(&root).unwrap();
}

// ---- `--light-out` 侧车（同一 issue 的第二处写点）----
//
// `fit_from_normals` 要求掩码像素 >= 64，法线还要够散才可解，所以这里用 16×16
// 场景：`seg` 只挖掉前 4 个像素，法线取一个倾斜场，亮度由线性模型生成。

fn write_png_sized(path: &Path, w: usize, h: usize, pixels: &[u8]) {
    let file = File::create(path).unwrap();
    let mut encoder = png::Encoder::new(file, w as u32, h as u32);
    encoder.set_color(png::ColorType::Rgb);
    encoder.set_depth(png::BitDepth::Eight);
    let mut writer = encoder.write_header().unwrap();
    writer.write_image_data(pixels).unwrap();
}

fn write_npy_f32_3(path: &Path, data: &[f32], h: usize, w: usize, c: usize) {
    let mut header =
        format!("{{'descr': '<f4', 'fortran_order': False, 'shape': ({h}, {w}, {c}), }}");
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

fn make_light_scene(scene: &Path) {
    for sub in ["rgb", "seg", "depth", "meta", "normal"] {
        fs::create_dir_all(scene.join(sub)).unwrap();
    }
    let (w, h) = (16usize, 16usize);
    let seg: Vec<i32> = (0..w * h).map(|i| if i < 4 { 0 } else { 1 }).collect();
    let mut nrm = Vec::with_capacity(w * h * 3);
    let mut px = Vec::with_capacity(w * h * 3);
    for y in 0..h {
        for x in 0..w {
            let nx = (x as f32 - 8.0) / 8.0;
            let ny = (y as f32 - 8.0) / 8.0;
            let nz = 0.6f32;
            let len = (nx * nx + ny * ny + nz * nz).sqrt();
            nrm.extend_from_slice(&[nx / len, ny / len, nz / len]);
            let lum = (0.5 + 0.2 * nx + 0.1 * ny).clamp(0.0, 1.0);
            let v = (lum * 255.0).round() as u8;
            px.extend_from_slice(&[v, v, v]);
        }
    }
    for f in [0usize, 1] {
        let name = format!("{f:06}");
        write_png_sized(&scene.join("rgb").join(format!("{name}.png")), w, h, &px);
        write_npy_f32_3(
            &scene.join("normal").join(format!("{name}.npy")),
            &nrm,
            h,
            w,
            3,
        );
        trit_parts::data::write_npy_i32(&scene.join("seg").join(format!("{name}.npy")), &seg, w, h)
            .unwrap();
        write_npy_f32(
            &scene.join("depth").join(format!("{name}.npy")),
            &vec![1.5f32; w * h],
            w,
            h,
        );
        fs::write(
            scene.join("meta").join(format!("{name}.json")),
            r#"{"K":[[100.0,0.0,8.0],[0.0,100.0,8.0],[0.0,0.0,1.0]],"T_cw":[[1.0,0.0,0.0,0.0],[0.0,1.0,0.0,0.0],[0.0,0.0,1.0,0.0],[0.0,0.0,0.0,1.0]]}"#,
        )
        .unwrap();
    }
}

fn light_fixture(tag: &str) -> (PathBuf, PathBuf, PathBuf) {
    let root = std::env::temp_dir().join(format!("trit-1133-light-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    let scene = root.join("scene");
    make_light_scene(&scene);
    let tex = root.join("tex.png");
    write_png(&tex);
    (root, scene, tex)
}

fn run_light(scene: &Path, tex: &Path, obj: &Path, light: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .args(["mesh-tex", "--scene"])
        .arg(scene)
        .args(["--frames", "0,1", "--cell", "0.02", "--tex"])
        .arg(tex)
        .arg("--out")
        .arg(obj.with_extension("ply"))
        .arg("--obj")
        .arg(obj)
        .arg("--light-out")
        .arg(light)
        .output()
        .unwrap()
}

#[test]
fn light_out_written_and_refused_when_hardlinked() {
    let (root, scene, tex) = light_fixture("ok");
    let obj = root.join("mesh.obj");
    let light = root.join("light.json");
    let run_out = run_light(&scene, &tex, &obj, &light);
    assert!(
        run_out.status.success(),
        "正常光照侧车导出失败: {run_out:?}"
    );
    assert!(
        fs::read_to_string(&light)
            .unwrap()
            .contains("lambert-normal-fit"),
        "光照侧车应写出"
    );

    let victim = root.join("victim.json");
    fs::write(&victim, VICTIM).unwrap();
    let linked = root.join("linked.json");
    fs::hard_link(&victim, &linked).unwrap();
    let run_out = run_light(&scene, &tex, &root.join("m2.obj"), &linked);
    assert!(
        !run_out.status.success(),
        "光照侧车硬链接必须拒绝: {run_out:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM, "受害者不得被写");
    fs::remove_dir_all(&root).unwrap();
}
