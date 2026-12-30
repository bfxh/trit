//! 事件日志落盘：经输出闸门写入，拒绝符号链接/硬链接共享 inode。

use std::path::Path;

use anyhow::{Context, Result};

pub(crate) fn write_events(path: &Path, text: &str) -> Result<()> {
    trit_fsguard::save::write(path, text, "事件日志")
        .map_err(anyhow::Error::msg)
        .with_context(|| format!("写 {} 失败", path.display()))
}

#[cfg(test)]
mod tests {
    use super::write_events;
    use std::path::PathBuf;

    fn scratch(tag: &str) -> PathBuf {
        let dir =
            std::env::temp_dir().join(format!("trit-procscan-guard-{}-{tag}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn events_write_regular_and_refuse_hardlink() {
        let dir = scratch("guard");
        let out = dir.join("events.jsonl");
        write_events(&out, "{\"kind\":\"start\"}\n").expect("普通事件文件可写");
        assert_eq!(
            std::fs::read_to_string(&out).unwrap(),
            "{\"kind\":\"start\"}\n"
        );

        let victim = dir.join("victim.txt");
        trit_fsguard::save::write(&victim, b"ORIGINAL", "夹具").unwrap();
        let linked = dir.join("linked.jsonl");
        std::fs::hard_link(&victim, &linked).unwrap();
        assert!(
            write_events(&linked, "overwritten").is_err(),
            "硬链接事件路径必须拒绝"
        );
        assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
