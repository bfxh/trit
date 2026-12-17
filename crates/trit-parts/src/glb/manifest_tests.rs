use super::*;

#[test]
fn manifest_paths_cannot_escape_the_package_dir() {
    let base = Path::new("pkg/meshes");
    // 真实产物就是这样引用上级的对象清单，必须放行。
    assert!(resolve(base, "../objects.manifest.json".into()).is_ok());
    assert!(resolve(base, "obj-1.obj".into()).is_ok());
    assert!(resolve(base, "sub/obj-1.obj".into()).is_ok());
    // 越出包目录就不行。
    assert!(resolve(base, "../../etc/passwd".into()).is_err());
    assert!(resolve(base, "a/../../../etc/passwd".into()).is_err());
    // 绝对路径也不允许，避免读包外文件。
    assert!(resolve(base, "/abs/obj-1.obj".into()).is_err());
}

#[cfg(unix)]
#[test]
fn symlink_escape_is_rejected() {
    use std::io::Write as _;
    use std::os::unix::fs::symlink;
    let root = std::env::temp_dir().join(format!("trit-glb-manifest-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&root);
    let base = root.join("pkg/meshes");
    std::fs::create_dir_all(&base).unwrap();
    std::fs::OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .open(root.join("secret.json"))
        .unwrap()
        .write_all(b"SECRET")
        .unwrap();
    symlink(root.join("secret.json"), base.join("leak.json")).unwrap();
    assert!(resolve(&base, "leak.json".into()).is_err());
    let _ = std::fs::remove_dir_all(&root);
}
