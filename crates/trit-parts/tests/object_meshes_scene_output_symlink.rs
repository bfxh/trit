//! `export-object-meshes --out <dir>` 的 `scene.obj` / `scene.mtl` 必须过闸（#1135）。
//!
//! `objmesh::write_scene` 原来用裸 `fs::write` 写这两个文件；如果目标目录里预置了
//! 同名硬链接/符号链接，就会截断包外文件。这里走真 CLI：`export-objects` 造对象目录，
//! 再给 `--layout` 让 `write_scene` 真的执行（不给布局时它不写 scene.*）。
//!
//! 触发用硬链接而不是符号链接：Windows 普通用户建不了符号链接（错误 1314），
//! 但硬链接可以，因此这三条在 Windows 会话里也真跑真断言。

#![cfg(feature = "gpu")]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

const VICTIM: &[u8] = b"ORIGINAL-SCENE-OBJ-1135";
const W: usize = 8;
const H: usize = 8;

fn write_npy_f32(path: &Path, data: &[f32], w: usize, h: usize) {
    let mut head = format!("{{'descr': '<f4', 'fortran_order': False, 'shape': ({h}, {w}), }}");
    let pad = (64 - (10 + head.len() + 1) % 64) % 64;
    head.push_str(&" ".repeat(pad));
    head.push('\n');
    let mut bytes = Vec::with_capacity(10 + head.len() + data.len() * 4);
    bytes.extend_from_slice(b"\x93NUMPY");
    bytes.extend_from_slice(&[1, 0]);
    bytes.extend_from_slice(&(head.len() as u16).to_le_bytes());
    bytes.extend_from_slice(head.as_bytes());
    for v in data {
        bytes.extend_from_slice(&v.to_le_bytes());
    }
    fs::write(path, bytes).unwrap();
}

fn scene(root: &Path) -> PathBuf {
    let dir = root.join("scene");
    for sub in ["seg", "depth", "meta", "rgb"] {
        fs::create_dir_all(dir.join(sub)).unwrap();
    }
    let mut ids = vec![0i32; W * H];
    for y in 0..H {
        for x in 0..W {
            ids[y * W + x] = if x < W / 2 { 1 } else { 2 };
        }
    }
    trit_parts::data::write_npy_i32(&dir.join("seg/000000.npy"), &ids, W, H).unwrap();
    write_npy_f32(&dir.join("depth/000000.npy"), &vec![2.0; W * H], W, H);
    let cam = "{\"K\": [[8, 0, 4], [0, 8, 4], [0, 0, 1]], \
               \"T_cw\": [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]]}";
    fs::write(dir.join("meta/000000.json"), cam).unwrap();
    trit_parts::data::write_rgb(&dir.join("rgb/000000.png"), W, H, &vec![0.5; W * H * 3]).unwrap();
    dir
}

fn bin() -> Command {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
}

fn setup(tag: &str) -> (PathBuf, PathBuf, PathBuf, PathBuf, PathBuf) {
    let root = std::env::temp_dir().join(format!("trit-1135-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(&root).unwrap();
    let sc = scene(&root);
    let objs = root.join("objects");
    let built = bin()
        .args(["export-objects", "--scene"])
        .arg(&sc)
        .arg("--out")
        .arg(&objs)
        .args(["--frames", "0"])
        .output()
        .unwrap();
    assert!(built.status.success(), "造对象目录失败: {built:?}");
    let (layout, out) = (root.join("layout.json"), root.join("meshes"));
    let rows: Vec<String> = [1, 2]
        .iter()
        .map(|id| {
            format!(
                "{{\"id\": {id}, \"yaw\": 0, \"translate\": [0, 0, 0], \
                 \"bbox_min\": [-0.5, -0.5, -0.5], \"bbox_max\": [0.5, 0.5, 0.5]}}"
            )
        })
        .collect();
    fs::write(&layout, format!("{{\"objects\": [{}]}}", rows.join(", "))).unwrap();
    (root, sc, objs, layout, out)
}

fn export(sc: &Path, objs: &Path, layout: &Path, out: &Path) -> Output {
    bin()
        .args(["export-object-meshes", "--scene"])
        .arg(sc)
        .arg("--objects")
        .arg(objs)
        .arg("--layout")
        .arg(layout)
        .arg("--out")
        .arg(out)
        .args(["--frames", "0"])
        .output()
        .unwrap()
}

#[test]
fn writes_scene_obj_and_mtl() {
    let (root, sc, objs, layout, out) = setup("ok");
    let run_out = export(&sc, &objs, &layout, &out);
    assert!(run_out.status.success(), "正常导出失败: {run_out:?}");
    let obj = fs::read_to_string(out.join("scene.obj")).unwrap();
    assert!(obj.starts_with("mtllib scene.mtl"), "{obj}");
    assert!(obj.contains("o obj-1"), "应含对象分组");
    assert!(
        fs::read_to_string(out.join("scene.mtl"))
            .unwrap()
            .contains("newmtl mat-1")
    );
    fs::remove_dir_all(&root).unwrap();
}

#[test]
fn scene_obj_hardlink_refused() {
    let (root, sc, objs, layout, out) = setup("obj-link");
    fs::create_dir_all(&out).unwrap();
    let victim = root.join("victim.obj");
    fs::write(&victim, VICTIM).unwrap();
    fs::hard_link(&victim, out.join("scene.obj")).unwrap();

    let run_out = export(&sc, &objs, &layout, &out);
    assert!(
        !run_out.status.success(),
        "scene.obj 是硬链接必须整体失败: {run_out:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM, "受害者不得被截断");
    assert!(
        !out.join("scene.mtl").exists(),
        "scene.obj 被拒后不得写 mtl"
    );
    fs::remove_dir_all(&root).unwrap();
}

#[test]
fn scene_mtl_hardlink_refused() {
    let (root, sc, objs, layout, out) = setup("mtl-link");
    fs::create_dir_all(&out).unwrap();
    let victim = root.join("victim.mtl");
    fs::write(&victim, VICTIM).unwrap();
    fs::hard_link(&victim, out.join("scene.mtl")).unwrap();

    let run_out = export(&sc, &objs, &layout, &out);
    assert!(
        !run_out.status.success(),
        "scene.mtl 是硬链接必须整体失败: {run_out:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM, "受害者不得被写");
    fs::remove_dir_all(&root).unwrap();
}
