//! `--verify-c` 的 C 驱动落盘：经过输出闸门写驱动文件，避免链接目标覆写。

use std::path::Path;

use anyhow::{Context, Result};

pub(super) fn write_driver(out_dir: &Path, nvars: usize) -> Result<()> {
    let driver_path = out_dir.join("direct_check.c");
    trit_fsguard::save::write(&driver_path, super::driver_source(nvars), "C 驱动")
        .map_err(anyhow::Error::msg)
        .with_context(|| format!("写 {} 失败", driver_path.display()))
}

#[cfg(test)]
mod tests {
    use super::write_driver;
    use std::path::PathBuf;

    fn scratch(tag: &str) -> PathBuf {
        let dir =
            std::env::temp_dir().join(format!("trit-build-verify-{}-{tag}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn write_driver_writes_regular_file_and_refuses_hardlink() {
        let dir = scratch("guard");
        write_driver(&dir, 2).expect("普通路径可写");
        let driver = dir.join("direct_check.c");
        assert!(
            std::fs::read_to_string(&driver)
                .unwrap()
                .contains("int8_t f")
        );

        let victim = dir.join("victim.txt");
        trit_fsguard::save::write(&victim, b"ORIGINAL", "夹具").unwrap();
        std::fs::remove_file(&driver).unwrap();
        std::fs::hard_link(&victim, &driver).unwrap();
        assert!(write_driver(&dir, 2).is_err(), "硬链接驱动目标必须拒绝");
        assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
