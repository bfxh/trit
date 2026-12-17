//! trit-parts 输出硬链接拒绝：写盘统一走 fsguard 原子替换后，
//! 预置硬链接不能截断或改写包外受害者文件。

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};

use trit_parts::depthunet::DepthUNet;
use trit_parts::mesh::{self, Mesh};
use trit_parts::splat::{Splat, write_ply_3dgs};
use trit_parts::{data, geo, uv};

const VICTIM: &[u8] = b"ORIGINAL-HARDLINK-VICTIM";

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-parts-hlink-{}-{tag}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn linked(dir: &Path, name: &str) -> (PathBuf, PathBuf) {
    let victim = dir.join("victim.bin");
    fs::write(&victim, VICTIM).unwrap();
    let out = dir.join(name);
    fs::hard_link(&victim, &out).unwrap();
    (victim, out)
}

fn assert_rejected(result: Result<(), impl std::fmt::Debug>, victim: &Path) {
    assert!(result.is_err(), "硬链接目标必须拒绝: {result:?}");
    assert_eq!(fs::read(victim).unwrap(), VICTIM, "受害者不得被改写");
}

#[test]
fn depthunet_save_hardlink_rejected() {
    let dir = scratch("depthunet");
    let (victim, out) = linked(&dir, "model.txt");
    let net = DepthUNet::new(1, 1, 1, false);
    assert_rejected(net.save(&out), &victim);
    fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn data_write_rgb_hardlink_rejected() {
    let dir = scratch("rgb");
    let (victim, out) = linked(&dir, "out.png");
    assert_rejected(data::write_rgb(&out, 1, 1, &[0.5, 0.5, 0.5]), &victim);
    fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn geo_write_ply_hardlink_rejected() {
    let dir = scratch("geo");
    let (victim, out) = linked(&dir, "cloud.ply");
    let parts = BTreeMap::from([(1, vec![[0.0, 0.0, 0.0]])]);
    assert_rejected(
        geo::write_ply(&out, &parts).map_err(|e| e.to_string()),
        &victim,
    );
    fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn mesh_write_ply_hardlinks_rejected() {
    let dir = scratch("mesh");
    let m = Mesh {
        verts: vec![[0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [0.0, 1.0, 0.0]],
        tris: vec![[0, 1, 2]],
    };
    let (victim, out) = linked(&dir, "mesh.ply");
    assert_rejected(mesh::write_ply(&out, &m), &victim);

    let (victim2, out2) = linked(&dir, "mesh-rgb.ply");
    assert_rejected(
        mesh::write_ply_rgb(&out2, &m, &[Some([1, 2, 3]), None, Some([4, 5, 6])]),
        &victim2,
    );
    fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn uv_write_obj_hardlinks_rejected() {
    let dir = scratch("uv");
    let m = Mesh {
        verts: vec![[0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [0.0, 1.0, 0.0]],
        tris: vec![[0, 1, 2]],
    };
    let uvs = vec![[[0.0f32, 0.0]; 3]];

    let (victim, obj) = linked(&dir, "mesh.obj");
    assert_rejected(uv::write_obj(&obj, &m, &uvs, "t.png"), &victim);

    let (victim_mtl, _) = linked(&dir, "mesh2.mtl");
    let obj2 = dir.join("mesh2.obj");
    assert_rejected(uv::write_obj(&obj2, &m, &uvs, "t.png"), &victim_mtl);
    fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn splat_write_ply_hardlink_rejected() {
    let dir = scratch("splat");
    let (victim, out) = linked(&dir, "splat.ply");
    let splats = vec![Splat {
        pos: [0.0, 0.0, 0.0],
        scale: 0.1,
        color: [0.5, 0.5, 0.5],
        alpha: 0.5,
    }];
    assert_rejected(write_ply_3dgs(&out, &splats), &victim);
    fs::remove_dir_all(&dir).unwrap();
}
