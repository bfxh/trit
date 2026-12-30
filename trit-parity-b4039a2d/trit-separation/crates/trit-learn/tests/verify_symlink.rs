//! 裁决记录写盘的安全闸门：符号链接、目录目标都必须被拒绝。

use std::path::PathBuf;

fn tmp(tag: &str) -> PathBuf {
    let p = std::env::temp_dir().join(format!("trit-verify-guard-{tag}-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&p);
    std::fs::create_dir_all(&p).unwrap();
    p
}

#[test]
fn directory_target_is_rejected() {
    let dir = tmp("dir");
    let base = dir.join("model.ply");
    let out = dir.join("model.ply.verify.json");
    std::fs::create_dir(&out).unwrap();
    let err = trit_learn::verify::publish_base(&base, true, None, "record").unwrap_err();
    assert!(err.contains("不是普通文件"), "{err}");
    assert!(out.is_dir(), "目录目标不能被替换");
    let _ = std::fs::remove_dir_all(&dir);
}

#[cfg(unix)]
#[test]
fn default_verdict_symlink_is_rejected() {
    use std::os::unix::fs::symlink;
    let dir = tmp("default");
    let victim = dir.join("victim.txt");
    std::fs::write(&victim, "ORIGINAL").unwrap();
    let base = dir.join("model.ply");
    for (name, pass) in [
        ("model.ply.verify.json", true),
        ("model.ply.verify.reject.json", false),
    ] {
        let link = dir.join(name);
        symlink(&victim, &link).unwrap();
        let err = trit_learn::verify::publish_base(&base, pass, None, "record").unwrap_err();
        assert!(err.contains("不是普通文件"), "{err}");
        assert_eq!(std::fs::read_to_string(&victim).unwrap(), "ORIGINAL");
        std::fs::remove_file(&link).unwrap();
    }
    let _ = std::fs::remove_dir_all(&dir);
}

#[cfg(unix)]
#[test]
fn custom_json_out_symlink_is_rejected() {
    use std::os::unix::fs::symlink;
    let dir = tmp("custom");
    let victim = dir.join("victim.txt");
    std::fs::write(&victim, "ORIGINAL").unwrap();
    let link = dir.join("side.json");
    symlink(&victim, &link).unwrap();
    let err = trit_learn::verify::publish_base(&dir.join("model.ply"), true, Some(&link), "record")
        .unwrap_err();
    assert!(err.contains("不是普通文件"), "{err}");
    assert_eq!(std::fs::read_to_string(&victim).unwrap(), "ORIGINAL");
    let _ = std::fs::remove_dir_all(&dir);
}
