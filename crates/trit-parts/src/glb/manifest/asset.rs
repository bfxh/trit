//! 对象素材路径闸门：PNG/OBJ 必须在 objects-mesh 目录内，且解析符号链接后仍不越界。

use std::path::{Component, Path, PathBuf};

pub(crate) fn resolve_asset(base: &Path, p: &str) -> Result<PathBuf, String> {
    let rel = PathBuf::from(p);
    if rel.is_absolute() || rel.has_root() {
        return Err(format!("素材路径不能是绝对路径: {p}"));
    }
    if rel.components().any(|c| {
        matches!(
            c,
            Component::ParentDir | Component::RootDir | Component::Prefix(_)
        )
    }) {
        return Err(format!("素材路径不能含越界分量: {p}"));
    }
    let base = base
        .canonicalize()
        .map_err(|error| format!("{}: {error}", base.display()))?;
    let resolved = base
        .join(&rel)
        .canonicalize()
        .map_err(|error| format!("{p}: {error}"))?;
    if !resolved.starts_with(&base) {
        return Err(format!("素材路径越出 objects-mesh 目录: {p}"));
    }
    Ok(resolved)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rejects_absolute_and_parent_components() {
        let base = Path::new("pkg/meshes");
        assert!(resolve_asset(base, "/etc/passwd").is_err());
        assert!(resolve_asset(base, "../outside.png").is_err());
    }

    #[cfg(unix)]
    #[test]
    fn rejects_symlink_escape() {
        use std::os::unix::fs::symlink;
        let dir = std::env::temp_dir().join(format!("trit-glb-asset-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(dir.join("meshes")).unwrap();
        std::fs::write(dir.join("secret.bin"), b"SECRET").unwrap();
        symlink(dir.join("secret.bin"), dir.join("meshes/leak.png")).unwrap();
        assert!(resolve_asset(&dir.join("meshes"), "leak.png").is_err());
        let _ = std::fs::remove_dir_all(&dir);
    }
}
