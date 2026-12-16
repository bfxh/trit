#![cfg(unix)]
//! 产物路径符号链接拒绝（#850）。
use std::fs;
use std::path::PathBuf;
use std::process::Command;
fn scratch() -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-build-850-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    dir
}
#[cfg(unix)]
#[test]
fn symlinked_artifact_is_rejected_and_victim_untouched() {
    let root = scratch();
    let source = root.join("demo.tri");
    fs::write(&source, "a & b\n").unwrap();
    let outside = root.join("outside");
    fs::create_dir_all(&outside).unwrap();
    let victim = outside.join("victim.txt");
    fs::write(&victim, b"ORIGINAL-VICTIM-CONTENT").unwrap();
    let out = root.join("out");
    fs::create_dir_all(&out).unwrap();
    std::os::unix::fs::symlink("../outside/victim.txt", out.join("lookup.c")).unwrap();
    let output = Command::new(env!("CARGO_BIN_EXE_trit-build"))
        .arg(&source)
        .arg("--out")
        .arg(&out)
        .arg("--full")
        .output()
        .expect("运行 trit-build");
    assert_ne!(output.status.code(), Some(0));
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert!(stderr.contains("符号链接"), "{stderr}");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL-VICTIM-CONTENT");
    fs::remove_dir_all(&root).unwrap();
}
