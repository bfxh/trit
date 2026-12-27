//! 回归测试：尾部 `/`、`/.` 与中间 `/./` 不能绕过符号链接目录与输出闸门。

#[cfg(unix)]
mod unix_tests {
    use std::path::{Path, PathBuf};
    use trit_fsguard::dir::{check_dir, ensure_dir};
    use trit_fsguard::reject_output;

    fn scratch(tag: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!(
            "trit-fsguard-trailing-{}-{tag}",
            std::process::id()
        ));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn trailing_slash_and_dot_do_not_bypass_symlink_guard() {
        let dir = scratch("slash-dot");
        let outside = dir.join("outside");
        std::fs::create_dir_all(&outside).unwrap();
        let link = dir.join("link");
        std::os::unix::fs::symlink(&outside, &link).unwrap();

        let with_slash = PathBuf::from(format!("{}/", link.display()));
        let with_dot = PathBuf::from(format!("{}/.", link.display()));
        let nested_dot_out = PathBuf::from(format!("{}/./out.glb", link.display()));

        assert!(check_dir(&with_slash, "输出目录").is_err());
        assert!(ensure_dir(&with_slash, "输出目录").is_err());
        assert!(check_dir(&with_dot, "输出目录").is_err());
        assert!(ensure_dir(&with_dot, "输出目录").is_err());
        assert!(reject_output(&nested_dot_out, "输出").is_err());

        // 正常目录带尾部斜杠仍应放行
        let plain_slash = PathBuf::from(format!("{}/", outside.display()));
        assert!(check_dir(&plain_slash, "输出目录").is_ok());
        assert!(check_dir(Path::new(""), "输出目录").is_ok());

        std::fs::remove_dir_all(&dir).unwrap();
    }
}
