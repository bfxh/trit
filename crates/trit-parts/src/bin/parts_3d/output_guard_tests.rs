//! `output_guard` 回归（#999）：硬链接不能被截断，普通文件仍可覆盖。

use super::{reject, write_bytes};
use std::path::PathBuf;

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-parts-guard-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn hardlink_is_rejected_and_victim_untouched() {
    let dir = scratch("hardlink");
    let victim = dir.join("victim.glb");
    let out = dir.join("out.glb");
    std::fs::write(&victim, b"ORIGINAL").unwrap();
    std::fs::hard_link(&victim, &out).unwrap();

    assert!(reject(&out).is_err());
    assert!(write_bytes(&out, b"REPLACED").is_err());
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");

    std::fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn regular_file_is_still_overwritable() {
    let dir = scratch("regular");
    let out = dir.join("scene.glb");
    std::fs::write(&out, b"OLD").unwrap();

    write_bytes(&out, b"NEW").unwrap();
    assert_eq!(std::fs::read(&out).unwrap(), b"NEW");
    assert!(reject(&dir.join("missing.glb")).is_ok());

    std::fs::remove_dir_all(&dir).unwrap();
}
