//! 临时夹具写入：经输出闸门落盘，拒绝符号链接/硬链接目标。

use std::path::Path;

use anyhow::Result;

pub(crate) fn write_scratch_file(path: &Path, body: &[u8], noun: &str) -> Result<()> {
    trit_fsguard::save::write(path, body, noun).map_err(anyhow::Error::msg)
}

#[cfg(test)]
mod tests {
    use super::write_scratch_file;
    use std::path::PathBuf;

    fn scratch(tag: &str) -> PathBuf {
        let dir =
            std::env::temp_dir().join(format!("trit-redteam-output-{}-{tag}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn scratch_writes_regular_and_refuses_hardlink() {
        let dir = scratch("guard");
        let out = dir.join("cases.bin");
        write_scratch_file(&out, b"abc", "用例文件").expect("普通文件可写");
        assert_eq!(std::fs::read(&out).unwrap(), b"abc");

        let victim = dir.join("victim.bin");
        let linked = dir.join("harness.c");
        trit_fsguard::save::write(&victim, b"ORIGINAL", "夹具").unwrap();
        std::fs::hard_link(&victim, &linked).unwrap();
        assert!(
            write_scratch_file(&linked, b"overwritten", "harness 源码").is_err(),
            "硬链接临时文件必须拒绝"
        );
        assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
