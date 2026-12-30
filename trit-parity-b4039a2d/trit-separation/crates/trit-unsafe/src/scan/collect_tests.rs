//! 源码树枚举的路径边界：根内 `.rs` 正常收集，符号链接一律跳过。

use super::collect_rust_files;

#[test]
fn collects_regular_rust_files_inside_root() {
    let dir = std::env::temp_dir().join(format!("trit-unsafe-collect-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(dir.join("src")).unwrap();
    std::fs::write(dir.join("src/lib.rs"), "fn main() {}").unwrap();
    let files = collect_rust_files(&dir, 10);
    assert_eq!(files.len(), 1);
    assert!(files[0].ends_with("src/lib.rs"));
    let _ = std::fs::remove_dir_all(&dir);
}

#[cfg(unix)]
#[test]
fn skips_file_and_directory_symlinks() {
    use std::os::unix::fs::symlink;
    let dir = std::env::temp_dir().join(format!("trit-unsafe-links-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(dir.join("root/src")).unwrap();
    std::fs::create_dir_all(dir.join("outside")).unwrap();
    std::fs::write(
        dir.join("outside/secret.rs"),
        "unsafe { std::ptr::read(0x1 as *const u8); }",
    )
    .unwrap();
    symlink(dir.join("outside/secret.rs"), dir.join("root/src/leak.rs")).unwrap();
    symlink(dir.join("outside"), dir.join("root/src/leakdir")).unwrap();
    let files = collect_rust_files(&dir.join("root"), 10);
    assert!(files.is_empty(), "符号链接不得进入扫描列表: {files:?}");
    let _ = std::fs::remove_dir_all(&dir);
}
