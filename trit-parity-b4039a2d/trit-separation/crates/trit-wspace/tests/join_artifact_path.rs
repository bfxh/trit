//! `join-artifact` 不得读取分片目录外的 WSP1（绝对路径 / 符号链接）。

use std::path::Path;
use std::process::{Command, Output};

fn run(dir: &Path, out: &Path) -> Output {
    Command::new(env!("CARGO_BIN_EXE_trit-wspace"))
        .args([
            "join-artifact",
            dir.to_str().unwrap(),
            "--out",
            out.to_str().unwrap(),
        ])
        .output()
        .unwrap()
}

fn write_manifest(dir: &Path, file: &str) {
    let manifest = format!(
        "{{\"rows\":1,\"cols\":1,\"shard_rows\":1,\
         \"shards\":[{{\"file\":\"{file}\",\"start\":0,\"rows\":1}}]}}"
    );
    std::fs::write(dir.join("manifest.json"), manifest).unwrap();
}

#[test]
fn absolute_shard_path_is_rejected() {
    let root = std::env::temp_dir().join(format!("trit-join-abs-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&root);
    let parts = root.join("parts");
    std::fs::create_dir_all(&parts).unwrap();
    let outside = root.join("outside.wsp");
    std::fs::write(&outside, "not a wsp").unwrap();
    write_manifest(&parts, &outside.to_string_lossy().replace('\\', "/"));
    let out = root.join("joined.wsp");
    assert!(!run(&parts, &out).status.success());
    assert!(!out.exists());
    let _ = std::fs::remove_dir_all(&root);
}

#[cfg(unix)]
#[test]
fn symlink_shard_path_is_rejected() {
    use std::os::unix::fs::symlink;
    let root = std::env::temp_dir().join(format!("trit-join-link-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&root);
    let parts = root.join("parts");
    std::fs::create_dir_all(&parts).unwrap();
    let outside = root.join("outside.wsp");
    std::fs::write(&outside, "not a wsp").unwrap();
    symlink(&outside, parts.join("part.wsp")).unwrap();
    write_manifest(&parts, "part.wsp");
    let out = root.join("joined.wsp");
    assert!(!run(&parts, &out).status.success());
    assert!(!out.exists());
    let _ = std::fs::remove_dir_all(&root);
}
