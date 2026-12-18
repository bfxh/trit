//! 子进程输出转发：日志非法时拒绝写盘，但仍持续排空管道，避免子进程阻塞。

use std::io::Read;
use std::path::PathBuf;

use super::guard_io;

/// 把子进程输出原样追加进日志——日志 mtime 就是看门狗的心跳源。
/// 日志路径被拒绝时仍读空 reader，否则管道写满会让训练子进程卡死。
pub(super) fn tee(r: impl Read + Send + 'static, log: PathBuf) -> std::io::Result<()> {
    let writable = guard_io::reject_symlink(&log).is_ok();
    std::thread::Builder::new()
        .spawn(move || {
            let mut r = std::io::BufReader::new(r);
            let mut buf = [0u8; 4096];
            loop {
                match r.read(&mut buf) {
                    Ok(0) | Err(_) => break,
                    Ok(n) if writable => {
                        let _ = trit_fsguard::save::append(&log, &buf[..n], "guard 日志");
                    }
                    Ok(_) => {}
                }
            }
        })
        .map(|_| ())
}
#[cfg(test)]
mod tests {
    use super::tee;
    use std::io::{self, Read};
    use std::sync::Arc;
    use std::sync::atomic::{AtomicUsize, Ordering};
    use std::time::{Duration, Instant};
    struct Fill {
        remaining: usize,
        read: Arc<AtomicUsize>,
    }
    impl Read for Fill {
        fn read(&mut self, buf: &mut [u8]) -> io::Result<usize> {
            if self.remaining == 0 {
                return Ok(0);
            }
            let n = self.remaining.min(buf.len());
            self.remaining -= n;
            self.read.fetch_add(n, Ordering::SeqCst);
            Ok(n)
        }
    }
    fn scratch(tag: &str) -> std::path::PathBuf {
        let dir =
            std::env::temp_dir().join(format!("parts-guard-tee-{}-{tag}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }
    fn wait_until(mut done: impl FnMut() -> bool) {
        let deadline = Instant::now() + Duration::from_secs(5);
        while !done() && Instant::now() < deadline {
            std::thread::sleep(Duration::from_millis(10));
        }
    }
    #[test]
    fn rejected_log_still_drains_reader() {
        let dir = scratch("drain");
        let log = dir.join("not-a-file");
        std::fs::create_dir(&log).unwrap();
        let total = 1024 * 1024;
        let read = Arc::new(AtomicUsize::new(0));
        tee(
            Fill {
                remaining: total,
                read: Arc::clone(&read),
            },
            log.clone(),
        )
        .unwrap();
        wait_until(|| read.load(Ordering::SeqCst) == total);
        assert_eq!(read.load(Ordering::SeqCst), total, "拒绝日志后仍须排空管道");
        assert!(log.is_dir(), "被拒绝的日志路径不应被改写");
        let _ = std::fs::remove_dir_all(&dir);
    }
    #[test]
    fn regular_log_receives_output() {
        let dir = scratch("write");
        let log = dir.join("guard.log");
        let payload = b"hello guard log".to_vec();
        tee(std::io::Cursor::new(payload.clone()), log.clone()).unwrap();
        wait_until(|| std::fs::read(&log).ok().as_deref() == Some(payload.as_slice()));
        assert_eq!(std::fs::read(&log).unwrap_or_default(), payload);
        let _ = std::fs::remove_dir_all(&dir);
    }
}
