//! journal 路径闸门：拒绝符号链接，避免追加/临时写跟随到外部文件。

use std::io;
use std::path::Path;

pub(crate) fn reject(path: &Path) -> io::Result<()> {
    if std::fs::symlink_metadata(path).is_ok_and(|meta| meta.file_type().is_symlink()) {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            format!("{} 是符号链接", path.display()),
        ));
    }
    Ok(())
}

#[cfg(all(test, unix))]
mod tests {
    use super::*;

    #[test]
    fn symlink_is_rejected() {
        use std::os::unix::fs::symlink;
        let dir = std::env::temp_dir().join(format!("trit-journal-guard-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        std::fs::write(dir.join("victim"), "ORIGINAL").unwrap();
        symlink(dir.join("victim"), dir.join("repo.tritj")).unwrap();
        assert!(reject(&dir.join("repo.tritj")).is_err());
        assert!(reject(&dir.join("missing")).is_ok());
        let _ = std::fs::remove_dir_all(&dir);
    }
}
