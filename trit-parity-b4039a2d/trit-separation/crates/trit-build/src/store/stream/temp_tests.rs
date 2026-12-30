use std::fs::OpenOptions;
use std::io::Write as _;

use super::temp::write_temp_file;

fn put(path: &std::path::Path, body: &[u8]) {
    let mut file = OpenOptions::new()
        .create(true)
        .write(true)
        .truncate(true)
        .open(path)
        .unwrap();
    file.write_all(body).unwrap();
}

#[test]
fn write_temp_rejects_links_and_writes_regular_target() {
    let dir = std::env::temp_dir().join(format!("trit-build-temp-sec-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    let victim = dir.join("victim.bin");
    let dest = dir.join("out.bin");
    put(&victim, b"ORIGINAL");
    #[cfg(unix)]
    {
        std::os::unix::fs::symlink(&victim, &dest).unwrap();
        assert!(write_temp_file(&dest, b"NEW", "输出").is_err());
        assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
        std::fs::remove_file(&dest).unwrap();
    }
    std::fs::hard_link(&victim, &dest).unwrap();
    assert!(write_temp_file(&dest, b"NEW", "输出").is_err());
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_file(&dest).unwrap();

    write_temp_file(&dest, b"NEW", "输出").unwrap();
    assert_eq!(std::fs::read(&dest).unwrap(), b"NEW");
    let leftover: Vec<_> = std::fs::read_dir(&dir)
        .unwrap()
        .filter_map(Result::ok)
        .filter(|entry| entry.file_name() != "victim.bin" && entry.file_name() != "out.bin")
        .collect();
    assert!(leftover.is_empty(), "不应留下临时文件: {leftover:?}");
    std::fs::remove_dir_all(&dir).unwrap();
}
