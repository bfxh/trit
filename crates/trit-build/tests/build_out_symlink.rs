//! `trit-build` 必须拒绝 `--out` 目录链接、清单链接与产物链接（#970）。

#![cfg(unix)]

use std::fs;
use std::path::Path;
use std::process::{Command, Output};

const VICTIM: &[u8] = b"ORIGINAL-VICTIM-970";

fn run(source: &Path, out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_trit-build"))
        .arg(source)
        .arg("--out")
        .arg(out)
        .output()
        .unwrap()
}

fn symlink(target: &Path, link: &Path) {
    std::os::unix::fs::symlink(target, link).unwrap();
}

#[test]
fn out_dir_and_manifest_links_are_rejected() {
    let root = std::env::temp_dir().join(format!("trit-970-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(&root).unwrap();
    let source = root.join("ok.tri");
    fs::write(&source, "a & b\n").unwrap();
    let victim = root.join("victim.txt");
    fs::write(&victim, VICTIM).unwrap();

    let realout = root.join("outside").join("realout");
    fs::create_dir_all(&realout).unwrap();
    let outlink = root.join("outlink");
    symlink(&realout, &outlink);
    let dir_run = run(&source, &outlink);
    assert!(!dir_run.status.success(), "目录链接必须拒绝: {dir_run:?}");
    assert_eq!(
        fs::read_dir(&realout).unwrap().count(),
        0,
        "不得写到链接目标"
    );

    let out_json = root.join("out-json");
    fs::create_dir_all(&out_json).unwrap();
    symlink(&victim, &out_json.join("build.json"));
    let json_run = run(&source, &out_json);
    assert!(!json_run.status.success(), "清单链接必须拒绝: {json_run:?}");
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);

    let out_art = root.join("out-artifact");
    fs::create_dir_all(&out_art).unwrap();
    symlink(&victim, &out_art.join("expr.txt"));
    let art_run = run(&source, &out_art);
    assert!(!art_run.status.success(), "产物链接必须拒绝: {art_run:?}");
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);
    fs::remove_dir_all(&root).unwrap();
}
