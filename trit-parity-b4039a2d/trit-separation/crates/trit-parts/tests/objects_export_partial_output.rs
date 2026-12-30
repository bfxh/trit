//! `export-objects` 多产物同目录的失败语义：任一目标被拒即整体失败，
//! 不得留下自称完整的 `objects.manifest.json`。
//!
//! 顺序是 `obj-<id>.ply` 逐个写出 → 最后写清单。清单是「本次导出的对象集合完整」
//! 的唯一凭证（里面记每个对象的 sha/计数/包围盒），所以任一步被拒时必须非零退出
//! 且清单不得存在；否则下游会把缺对象的目录当完整导出消费。
//!
//! 触发方式用「末级是目录」：`trit_fsguard::reject_output` 对非普通文件在
//! Unix/Windows 一致拒绝，因此前两条用例在无符号链接权限的 Windows 会话里同样有效。

#![cfg(feature = "gpu")]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

/// 8×8 合成场景：左半对象 1、右半对象 2，深度恒为 2 m。
const W: usize = 8;
const H: usize = 8;

/// 最小 npy v1.0（`<f4`，2 维）；仓库只有 i32 的写入器，这里手写头。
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

fn setup(name: &str) -> (PathBuf, PathBuf) {
    let root = std::env::temp_dir().join(format!("{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(&root).unwrap();
    let sc = scene(&root);
    (root, sc)
}

fn run(sc: &Path, out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .args(["export-objects", "--scene"])
        .arg(sc)
        .arg("--out")
        .arg(out)
        .args(["--frames", "0"])
        .output()
        .unwrap()
}

fn manifest(out: &Path) -> PathBuf {
    out.join("objects.manifest.json")
}

/// 首个对象目标被拒：整体失败，后续对象与清单都不写。
#[test]
fn first_object_refused_writes_no_manifest() {
    let (root, sc) = setup("trit-obj-partial-first");
    let out = root.join("out");
    fs::create_dir_all(out.join("obj-1.ply")).unwrap();

    let run_out = run(&sc, &out);
    assert!(
        !run_out.status.success(),
        "首个对象被拒必须整体失败: {run_out:?}"
    );
    assert!(out.join("obj-1.ply").is_dir(), "冲突目标必须保持原状");
    assert!(!out.join("obj-2.ply").exists(), "被拒后不得继续写后续对象");
    assert!(!manifest(&out).exists(), "失败运行不得留下完成清单");
    fs::remove_dir_all(&root).unwrap();
}

/// 对象都写成、卡在清单：可以留 PLY，但清单不得出现。
#[test]
fn manifest_refused_leaves_no_manifest() {
    let (root, sc) = setup("trit-obj-partial-manifest");
    let out = root.join("out");
    fs::create_dir_all(out.join("objects.manifest.json")).unwrap();

    let run_out = run(&sc, &out);
    assert!(
        !run_out.status.success(),
        "清单被拒必须整体失败: {run_out:?}"
    );
    assert!(
        out.join("objects.manifest.json").is_dir(),
        "冲突目标必须保持原状"
    );
    assert_eq!(
        fs::read_dir(&out).unwrap().count(),
        3,
        "只应有两个对象 PLY 与冲突目录，不得有其它产物"
    );
    fs::remove_dir_all(&root).unwrap();
}

/// 第二个对象是符号链接：立即中止，受害者不变，清单不写。
#[cfg(unix)]
#[test]
fn symlinked_second_object_aborts_run() {
    const VICTIM: &[u8] = b"ORIGINAL-EXPORT-OBJECTS-981";
    let (root, sc) = setup("trit-obj-partial-link");
    let out = root.join("out");
    fs::create_dir_all(&out).unwrap();
    let victim = root.join("victim.ply");
    fs::write(&victim, VICTIM).unwrap();
    std::os::unix::fs::symlink(&victim, out.join("obj-2.ply")).unwrap();

    let run_out = run(&sc, &out);
    assert!(
        !run_out.status.success(),
        "对象链接必须整体失败: {run_out:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM, "受害者不得被写");
    assert!(!manifest(&out).exists(), "失败运行不得留下完成清单");
    fs::remove_dir_all(&root).unwrap();
}
