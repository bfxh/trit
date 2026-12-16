//! `parts-3d export-scene` 的 `--out` 目录与总清单必须拒绝链接（#986）。

#![cfg(all(feature = "gpu", unix))]

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

const VICTIM: &[u8] = b"ORIGINAL-SCENE-MANIFEST-VICTIM-986";

fn fake_parts3d(root: &Path) -> PathBuf {
    let script = root.join("fake-parts-3d.sh");
    fs::write(
        &script,
        r#"#!/bin/sh
cmd="$1"
out=""
prev=""
for a in "$@"; do
  if [ "$prev" = "--out" ]; then out="$a"; fi
  prev="$a"
done
case "$cmd" in
  export-asset)
    mkdir -p "$out"
    printf '{"levels": []}\n' > "$out/asset.manifest.json" ;;
  splat-export)
    mkdir -p "$(dirname "$out")"
    : > "$out"
    printf '{"count": 0}\n' > "$out.manifest.json" ;;
esac
exit 0
"#,
    )
    .unwrap();
    fs::set_permissions(&script, fs::Permissions::from_mode(0o755)).unwrap();
    script
}

fn run(out: &Path, fake: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .args([
            "export-scene",
            "--model",
            "missing.occ",
            "--scene",
            "missing",
        ])
        .arg("--out")
        .arg(out)
        .arg("--parts-3d")
        .arg(fake)
        .output()
        .unwrap()
}

fn fixture(tag: &str) -> (PathBuf, PathBuf) {
    let root = std::env::temp_dir().join(format!("trit-986-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(root.join("outside")).unwrap();
    (root.join("out"), fake_parts3d(&root))
}

#[test]
fn out_dir_link_rejected_before_children() {
    let (out, fake) = fixture("dir");
    let link = out.with_file_name("outlink");
    std::os::unix::fs::symlink(&out.parent().unwrap().join("outside"), &link).unwrap();
    let run_out = run(&link, &fake);
    assert!(!run_out.status.success(), "总目录链接必须拒绝: {run_out:?}");
    assert_eq!(
        fs::read_dir(out.parent().unwrap().join("outside"))
            .unwrap()
            .count(),
        0
    );
    fs::remove_dir_all(out.parent().unwrap()).unwrap();
}

#[test]
fn mesh_subdir_link_rejected() {
    let (out, fake) = fixture("mesh");
    fs::create_dir_all(&out).unwrap();
    std::os::unix::fs::symlink(out.parent().unwrap().join("outside"), out.join("mesh")).unwrap();
    let run_out = run(&out, &fake);
    assert!(
        !run_out.status.success(),
        "mesh 子目录链接必须拒绝: {run_out:?}"
    );
    fs::remove_dir_all(out.parent().unwrap()).unwrap();
}

#[test]
fn scene_manifest_link_rejected() {
    let (out, fake) = fixture("manifest");
    fs::create_dir_all(&out).unwrap();
    let victim = out.parent().unwrap().join("outside").join("victim.json");
    fs::write(&victim, VICTIM).unwrap();
    let link = out.join("scene.manifest.json");
    std::os::unix::fs::symlink(&victim, &link).unwrap();
    let run_out = run(&out, &fake);
    assert!(!run_out.status.success(), "总清单链接必须拒绝: {run_out:?}");
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);
    fs::remove_dir_all(out.parent().unwrap()).unwrap();
}
