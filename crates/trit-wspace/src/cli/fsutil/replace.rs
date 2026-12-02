//! 原子替换的最后一步：把同目录临时文件改名到目标。
//!
//! `std::fs::rename` 在 Windows 走 `MoveFileExW` + `MOVEFILE_REPLACE_EXISTING`，
//! 目标存在也能直接换。先删目标会在删与换之间留下读者看到文件消失的空窗，并发
//! 写者还会互删对方刚写好的工件，所以这里不删，只在被占用（sharing violation）
//! 时有界重试；重试耗尽就失败关闭，不留半成品。

use std::fs;

/// 把 `temp` 换到 `path`；失败时清掉 `temp`，目标保持原样。
pub(crate) fn replace_file(temp: &str, path: &str) -> Result<(), String> {
    let mut attempts = 0usize;
    loop {
        match fs::rename(temp, path) {
            Ok(()) => return Ok(()),
            Err(error)
                if cfg!(windows)
                    && error.kind() == std::io::ErrorKind::PermissionDenied
                    && attempts < 20 =>
            {
                attempts += 1;
                std::thread::sleep(std::time::Duration::from_millis(10));
            }
            Err(error) => {
                let _ = fs::remove_file(temp);
                return Err(format!("{path}: {error}"));
            }
        }
    }
}
