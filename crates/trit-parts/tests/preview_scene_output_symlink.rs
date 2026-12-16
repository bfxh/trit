//! `preview-scene` 的逐视角 PNG、拼图、清单与目录必须拒绝链接（#975）。

#![cfg(feature = "gpu")]

use std::fs;
use std::path::Path;
use std::process::{Command, Output};

const PNG_VICTIM: &[u8] = b"ORIGINAL-PREVIEW-PNG-975";
const JSON_VICTIM: &[u8] = b"ORIGINAL-PREVIEW-MANIFEST-975";

fn splats() -> Vec<trit_parts::splat::Splat> {
    vec![
        trit_parts::splat::Splat {
            pos: [-0.5, 0.0, 0.0],
            scale: 0.1,
            color: [0.8; 3],
            alpha: 0.8,
        },
        trit_parts::splat::Splat {
            pos: [0.5, 0.0, 0.0],
            scale: 0.1,
            color: [0.2; 3],
            alpha: 0.8,
        },
    ]
}

fn make_ply(path: &Path) {
    trit_parts::splat::write_ply_3dgs(path, &splats()).unwrap();
}

fn run(ply: &Path, out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .args(["preview-scene", "--splat"])
        .arg(ply)
        .arg("--out")
        .arg(out)
        .args(["--views", "1", "--res", "16", "--cols", "1"])
        .output()
        .unwrap()
}

fn setup(name: &str) -> (std::path::PathBuf, std::path::PathBuf, std::path::PathBuf) {
    let root = std::env::temp_dir().join(format!("{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    let outside = root.join("outside");
    fs::create_dir_all(&outside).unwrap();
    let ply = root.join("input.ply");
    make_ply(&ply);
    (root, ply, outside)
}

#[cfg(unix)]
#[test]
fn preview_scene_rejects_symlinks() {
    let (root, ply, outside) = setup("trit-975");
    let png_victim = outside.join("victim.png");
    fs::write(&png_victim, PNG_VICTIM).unwrap();
    let json_victim = outside.join("victim.json");
    fs::write(&json_victim, JSON_VICTIM).unwrap();

    let out_view = root.join("out-view");
    fs::create_dir_all(&out_view).unwrap();
    std::os::unix::fs::symlink(&png_victim, out_view.join("view-00.png")).unwrap();
    let view_run = run(&ply, &out_view);
    assert!(
        !view_run.status.success(),
        "视角 PNG 链接必须拒绝: {view_run:?}"
    );
    assert_eq!(fs::read(&png_victim).unwrap(), PNG_VICTIM);

    let out_json = root.join("out-json");
    fs::create_dir_all(&out_json).unwrap();
    std::os::unix::fs::symlink(&json_victim, out_json.join("preview.manifest.json")).unwrap();
    let json_run = run(&ply, &out_json);
    assert!(!json_run.status.success(), "清单链接必须拒绝: {json_run:?}");
    assert_eq!(fs::read(&json_victim).unwrap(), JSON_VICTIM);

    let dir_link = root.join("outdir");
    std::os::unix::fs::symlink(&outside, &dir_link).unwrap();
    let dir_run = run(&ply, &dir_link);
    assert!(!dir_run.status.success(), "目录链接必须拒绝: {dir_run:?}");
    assert!(!outside.join("view-00.png").exists());
    fs::remove_dir_all(&root).unwrap();
}

#[test]
fn normal_preview_scene_writes_outputs() {
    let (root, ply, _outside) = setup("trit-975-ok");
    let out = root.join("out");
    let run_out = run(&ply, &out);
    assert!(run_out.status.success(), "正常预览失败: {run_out:?}");
    for name in ["view-00.png", "preview.png", "preview.manifest.json"] {
        assert!(fs::metadata(out.join(name)).unwrap().len() > 0, "{name}");
    }
    fs::remove_dir_all(&root).unwrap();
}
