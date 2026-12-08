//! `list_pngs` 不得把目录里的符号链接当成 PNG 收集。
use std::path::Path;

#[rustfmt::skip]
#[test]
fn symlinked_png_is_skipped() {
    let dir = std::env::temp_dir().join(format!("trit-pack-list-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir); std::fs::create_dir_all(&dir).unwrap();
    std::fs::write(dir.join("real.png"), b"png").unwrap();
    #[cfg(unix)]
    std::os::unix::fs::symlink(dir.join("real.png"), dir.join("leak.png")).unwrap();
    #[cfg(windows)]
    if let Err(err) = std::os::windows::fs::symlink_file(dir.join("real.png"), dir.join("leak.png")) {
        if err.raw_os_error() == Some(1314) { eprintln!("跳过：当前会话无符号链接权限"); return; }
        panic!("创建符号链接失败: {err}");
    }
    let listed = trit_texture::pack::list_pngs(Path::new(&dir)).unwrap();
    assert_eq!(listed.len(), 1, "只应收集普通文件: {listed:?}");
    assert_eq!(listed[0].file_name().unwrap(), "real.png");
    let _ = std::fs::remove_dir_all(&dir);
}
