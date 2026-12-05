//! 过闸后写文件：`reject_output` + 整文件写入，错误串与各调用点原来的
//! `"{path}: {e}"` 一致，便于把裸 `fs::write` 逐行换掉而不改调用方的错误处理。

use std::fs;
use std::path::Path;

/// 拒绝链接/非普通文件后整文件写入（覆盖而非追加）。`noun` 用于错误信息。
pub fn write(path: &Path, body: impl AsRef<[u8]>, noun: &str) -> Result<(), String> {
    super::reject_output(path, noun)?;
    fs::write(path, body.as_ref()).map_err(|e| format!("{}: {e}", path.display()))
}

#[cfg(test)]
mod tests {
    use super::write;
    use std::path::PathBuf;

    fn scratch(tag: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!("trit-save-{}-{tag}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn writes_plain_file() {
        let dir = scratch("plain");
        let out = dir.join("w.tpc");
        write(&out, b"weights", "模型").unwrap();
        assert_eq!(std::fs::read(&out).unwrap(), b"weights");
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn refuses_hardlink_and_keeps_victim() {
        let dir = scratch("hardlink");
        let victim = dir.join("victim.tpc");
        let out = dir.join("w.tpc");
        std::fs::write(&victim, b"ORIGINAL").unwrap();
        std::fs::hard_link(&victim, &out).unwrap();

        let err = write(&out, b"REPLACED", "模型").unwrap_err();
        assert!(err.contains("硬链接"), "{err}");
        assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn refuses_directory() {
        let dir = scratch("dir");
        assert!(write(&dir, b"x", "模型").is_err());
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[cfg(unix)]
    #[test]
    fn refuses_symlink() {
        let dir = scratch("symlink");
        let victim = dir.join("victim.tpc");
        let out = dir.join("w.tpc");
        std::fs::write(&victim, b"ORIGINAL").unwrap();
        std::os::unix::fs::symlink(&victim, &out).unwrap();

        assert!(write(&out, b"REPLACED", "模型").is_err());
        assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
