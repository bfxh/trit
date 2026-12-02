//! 原子替换：临时文件写完后直接 rename 到目标。
//!
//! `std::fs::rename` 在 Unix 是原子替换，在 Windows 走 `MoveFileExW` +
//! `MOVEFILE_REPLACE_EXISTING`，目标存在也能直接换。**不要先删目标**：删除与
//! rename 之间的窗口会让读者看到文件消失，并发写者还会互删对方刚写好的产物。
//! Windows 唯一需要处理的是目标被别的进程占用（sharing violation），短暂重试；
//! 重试仍失败就 fail-closed，保留目标原样。

use std::io;
use std::path::Path;
use std::time::Duration;

/// Windows 上被占用时的重试预算：20 × 10 ms。
const RETRY_LIMIT: usize = 20;
const RETRY_PAUSE: Duration = Duration::from_millis(10);

/// 把 `temp` 换成 `dest`。失败时清掉 `temp`，绝不碰 `dest`。
pub(crate) fn replace_file(temp: &Path, dest: &Path) -> io::Result<()> {
    let mut attempts = 0usize;
    loop {
        match std::fs::rename(temp, dest) {
            Ok(()) => return Ok(()),
            Err(error)
                if cfg!(windows)
                    && error.kind() == io::ErrorKind::PermissionDenied
                    && attempts < RETRY_LIMIT =>
            {
                attempts += 1;
                std::thread::sleep(RETRY_PAUSE);
            }
            Err(error) => {
                let _ = std::fs::remove_file(temp);
                return Err(error);
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    struct Dir(std::path::PathBuf);

    impl Drop for Dir {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    /// 夹具按测试名分目录：二进制内测试是并发线程，只按 pid 分会撞同一个 `ledger.json`，截断窗口里读到空文件。
    fn dir(tag: &str) -> Dir {
        let base = std::env::temp_dir();
        let path = base.join(format!("trit-io-atomic-{}-{tag}", std::process::id()));
        let _ = std::fs::remove_dir_all(&path);
        std::fs::create_dir_all(&path).expect("temp dir");
        Dir(path)
    }

    #[test]
    fn replace_swaps_whole_file_over_existing_target() {
        let dir = dir("swap");
        let dest = dir.0.join("ledger.json");
        let temp = dir.0.join("ledger.json.tmp");
        std::fs::write(&dest, b"old").unwrap();
        std::fs::write(&temp, b"new").unwrap();
        replace_file(&temp, &dest).expect("目标存在时 rename 就该直接覆盖");

        assert_eq!(std::fs::read(&dest).unwrap(), b"new");
        assert!(!temp.exists(), "换成功后不应留下 tmp");
    }

    #[test]
    fn failed_replace_leaves_target_alone() {
        let dir = dir("fail");
        let dest = dir.0.join("ledger.json");
        std::fs::write(&dest, b"old").unwrap();

        let error = replace_file(&dir.0.join("missing.tmp"), &dest);
        assert!(error.is_err());
        assert_eq!(std::fs::read(&dest).unwrap(), b"old");
    }
}
