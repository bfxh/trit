//! recovery 路径边界回归：硬链接不写穿、符号链接快照/祖先/源一律不跟随。

use std::fs;
use std::path::{Path, PathBuf};

use trit_immune::{BackupVault, Retention};

fn tmpdir(tag: &str) -> PathBuf {
    let dir =
        std::env::temp_dir().join(format!("trit-recovery-guard-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn restore_rejects_hardlink_without_touching_victim() {
    let base = tmpdir("hardlink");
    let vault = BackupVault::open(base.join(".trit"), Retention::default());
    let target = base.join("a.txt");
    fs::write(&target, "SNAP").unwrap();
    let info = vault.capture(&base, &[Path::new("a.txt")]).unwrap();
    assert_eq!(info.files, 1);

    let victim = base.join("victim.txt");
    fs::remove_file(&target).unwrap();
    fs::write(&victim, "VICTIM").unwrap();
    fs::hard_link(&victim, &target).unwrap();

    let error = vault.restore(&base, info.stamp_ms).unwrap_err();
    assert!(error.to_string().contains("硬链接"), "{error}");
    assert_eq!(fs::read_to_string(&target).unwrap(), "VICTIM");
    assert_eq!(fs::read_to_string(&victim).unwrap(), "VICTIM");
}

#[cfg(unix)]
mod unix {
    use super::*;
    use std::io;
    use std::os::unix::fs::symlink;

    #[test]
    fn restore_rejects_symlinked_snapshot_root() {
        let base = tmpdir("rootlink");
        let vault = BackupVault::open(base.join(".trit"), Retention::default());
        let outside = tmpdir("rootlink-outside");
        fs::write(outside.join("a.txt"), "OUTSIDE").unwrap();
        let backup_root = base.join(".trit").join("backup");
        fs::create_dir_all(&backup_root).unwrap();
        symlink(&outside, backup_root.join("42")).unwrap();

        let error = vault.restore(&base, 42).unwrap_err();
        assert_eq!(error.kind(), io::ErrorKind::InvalidData);
        assert!(!base.join("a.txt").exists());
        assert_eq!(
            fs::read_to_string(outside.join("a.txt")).unwrap(),
            "OUTSIDE"
        );
    }

    #[test]
    fn restore_rejects_symlink_inside_snapshot() {
        let base = tmpdir("innerlink");
        let vault = BackupVault::open(base.join(".trit"), Retention::default());
        let target = base.join("a.txt");
        fs::write(&target, "SNAP").unwrap();
        let info = vault.capture(&base, &[Path::new("a.txt")]).unwrap();
        let snapshot = base
            .join(".trit")
            .join("backup")
            .join(info.stamp_ms.to_string());
        let outside = tmpdir("innerlink-outside");
        fs::write(outside.join("secret.txt"), "SECRET").unwrap();
        symlink(outside.join("secret.txt"), snapshot.join("leak.txt")).unwrap();

        fs::write(&target, "CURRENT").unwrap();
        let error = vault.restore(&base, info.stamp_ms).unwrap_err();
        assert_eq!(error.kind(), io::ErrorKind::InvalidData);
        assert_eq!(fs::read_to_string(&target).unwrap(), "CURRENT");
    }

    #[test]
    fn restore_rejects_symlinked_parent_in_base() {
        let base = tmpdir("parentlink");
        let vault = BackupVault::open(base.join(".trit"), Retention::default());
        let sub = base.join("sub");
        fs::create_dir_all(&sub).unwrap();
        fs::write(sub.join("b.txt"), "SNAP").unwrap();
        let info = vault
            .capture(&base, &[Path::new("sub").join("b.txt").as_path()])
            .unwrap();
        assert_eq!(info.files, 1);

        fs::remove_dir_all(&sub).unwrap();
        let outside = tmpdir("parentlink-outside");
        fs::write(outside.join("b.txt"), "VICTIM").unwrap();
        symlink(&outside, &sub).unwrap();

        let error = vault.restore(&base, info.stamp_ms).unwrap_err();
        assert_eq!(error.kind(), io::ErrorKind::InvalidData);
        assert_eq!(fs::read_to_string(outside.join("b.txt")).unwrap(), "VICTIM");
    }

    #[test]
    fn capture_does_not_follow_symlink_source() {
        let base = tmpdir("srclink");
        let vault = BackupVault::open(base.join(".trit"), Retention::default());
        let outside = tmpdir("srclink-outside");
        fs::write(outside.join("secret.txt"), "SECRET").unwrap();
        symlink(outside.join("secret.txt"), base.join("leak.txt")).unwrap();

        let info = vault.capture(&base, &[Path::new("leak.txt")]).unwrap();
        assert_eq!(info.files, 0);
        let snapshot = base
            .join(".trit")
            .join("backup")
            .join(info.stamp_ms.to_string());
        assert!(!snapshot.join("leak.txt").exists());
    }

    #[test]
    fn capture_rejects_symlinked_parent_in_base() {
        let base = tmpdir("srcparent");
        let vault = BackupVault::open(base.join(".trit"), Retention::default());
        let outside = tmpdir("srcparent-outside");
        fs::write(outside.join("secret.txt"), "SECRET").unwrap();
        symlink(&outside, base.join("sub")).unwrap();

        let error = vault
            .capture(&base, &[Path::new("sub").join("secret.txt").as_path()])
            .unwrap_err();
        assert_eq!(error.kind(), io::ErrorKind::InvalidData);
    }
}
