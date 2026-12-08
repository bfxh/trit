//! `write_json` 不得跟随输出符号链接覆盖外部文件。
use std::path::Path;

#[rustfmt::skip]
#[test]
fn symlink_target_is_not_written() {
    let dir = std::env::temp_dir().join(format!("trit-json-write-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir); std::fs::create_dir_all(&dir).unwrap();
    let victim = dir.join("victim.json"); std::fs::write(&victim, "ORIGINAL").unwrap();
    let link = dir.join("report.json");
    #[cfg(unix)]
    std::os::unix::fs::symlink(&victim, &link).unwrap();
    #[cfg(windows)]
    if let Err(err) = std::os::windows::fs::symlink_file(&victim, &link) {
        if err.raw_os_error() == Some(1314) { eprintln!("跳过：当前会话无符号链接权限"); return; }
        panic!("创建符号链接失败: {err}");
    }
    let result = trit_learn::json::write_json(Path::new(&link), &trit_learn::json::Json::obj()); assert!(result.is_err(), "符号链接输出必须拒绝");
    assert_eq!(std::fs::read_to_string(&victim).unwrap(), "ORIGINAL"); let _ = std::fs::remove_dir_all(&dir);
}
