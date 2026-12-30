//! `pull` 的重试策略：连接类错误退避重试，验签/协议类错误一次就够。
//!
//! 为什么要有：部署窗口里对端重启，`pull` 拿到的是 `ConnectionRefused`，一次就失败——
//! 运维只好在外面套 `while` 循环；而套了循环就分不清「网络没起来（该等）」和
//! 「钥不对（等到天亮也没用）」，反而把真事故埋在噪音里。所以重试必须在进程内，
//! 且必须按错误种类决定要不要重试。
//!
//! `InvalidData` 一律不重试：那是帧头不对、HMAC 不验、adopt 拒采纳（见
//! `journal::monotone`）——同一条链路再试一次结果只会一样。

use std::io;
use std::time::Duration;

/// 退避基数与封顶：0.5s 起，翻倍，最多 5s（重试总数由 `--retry` 管，不靠延时堆）。
const BASE_MS: u64 = 500;
const CAP_MS: u64 = 5_000;

/// 这个错误值不值得再试一次。
pub(super) fn retryable(e: &io::Error) -> bool {
    use io::ErrorKind::*;
    matches!(
        e.kind(),
        ConnectionRefused
            | ConnectionReset
            | ConnectionAborted
            | BrokenPipe
            | TimedOut
            | WouldBlock
            | UnexpectedEof
            | AddrInUse
            | NotConnected
            | HostUnreachable
    )
}

/// 第 `attempt` 次重试前该等多久（0 基）。
fn delay(attempt: usize) -> Duration {
    Duration::from_millis((BASE_MS << attempt.min(8)).min(CAP_MS))
}

/// 跑 `f`，可重试错误最多再试 `extra` 次；返回最后一次的错误或成功值。
pub(super) fn run<T>(extra: usize, mut f: impl FnMut() -> io::Result<T>) -> io::Result<T> {
    let mut attempt = 0usize;
    loop {
        match f() {
            Ok(v) => return Ok(v),
            Err(e) if attempt < extra && retryable(&e) => {
                let wait = delay(attempt);
                eprintln!(
                    "  第 {}/{} 次重试（{}，{}ms 后）",
                    attempt + 1,
                    extra,
                    e,
                    wait.as_millis()
                );
                std::thread::sleep(wait);
                attempt += 1;
            }
            Err(e) => return Err(e),
        }
    }
}

/// 剥出 `--retry N`，其余参数原样交给通用解析（`serve` 见到它会报未知参数，符合预期）。
pub(super) fn split(args: &[String]) -> Result<(Vec<String>, usize), String> {
    let mut out = Vec::with_capacity(args.len());
    let mut extra = 0usize;
    let mut i = 0usize;
    while i < args.len() {
        if args[i] == "--retry" {
            let v = args.get(i + 1).ok_or("--retry 需要跟一个整数")?;
            extra = v.parse().map_err(|_| "--retry 需要跟一个整数")?;
            i += 2;
            continue;
        }
        out.push(args[i].clone());
        i += 1;
    }
    Ok((out, extra))
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::cell::Cell;

    fn err(kind: io::ErrorKind) -> io::Error {
        io::Error::new(kind, "boom")
    }

    #[test]
    fn connection_errors_are_retryable_auth_errors_are_not() {
        for kind in [
            io::ErrorKind::ConnectionRefused,
            io::ErrorKind::TimedOut,
            io::ErrorKind::UnexpectedEof,
            io::ErrorKind::ConnectionReset,
        ] {
            assert!(retryable(&err(kind)), "{kind:?} 该重试");
        }
        for kind in [
            io::ErrorKind::InvalidData,
            io::ErrorKind::NotFound,
            io::ErrorKind::PermissionDenied,
        ] {
            assert!(!retryable(&err(kind)), "{kind:?} 不该重试");
        }
    }

    #[test]
    fn auth_failure_is_tried_exactly_once() {
        let calls = Cell::new(0);
        let r: io::Result<()> = run(5, || {
            calls.set(calls.get() + 1);
            Err(err(io::ErrorKind::InvalidData))
        });
        assert!(r.is_err());
        assert_eq!(calls.get(), 1, "验签/协议错误重试只是浪费时间和刷屏");
    }

    #[test]
    fn run_gives_up_after_extra_attempts() {
        let calls = Cell::new(0);
        let r: io::Result<()> = run(2, || {
            calls.set(calls.get() + 1);
            Err(err(io::ErrorKind::ConnectionRefused))
        });
        assert!(r.is_err());
        assert_eq!(calls.get(), 3, "1 次首发 + 2 次重试");
    }

    #[test]
    fn succeeds_on_the_third_try() {
        let calls = Cell::new(0);
        let r = run(3, || {
            calls.set(calls.get() + 1);
            if calls.get() < 3 {
                return Err(err(io::ErrorKind::ConnectionRefused));
            }
            Ok(7usize)
        });
        assert_eq!(r.unwrap(), 7);
        assert_eq!(calls.get(), 3);
    }

    #[test]
    fn backoff_doubles_and_caps() {
        assert_eq!(delay(0).as_millis(), 500);
        assert_eq!(delay(1).as_millis(), 1_000);
        assert_eq!(delay(3).as_millis(), 4_000);
        assert_eq!(delay(4).as_millis(), 5_000, "封顶 5s");
        assert_eq!(delay(40).as_millis(), 5_000, "别让移位溢出");
    }

    #[test]
    fn split_strips_retry_and_keeps_the_rest() {
        let a: Vec<String> = ["127.0.0.1:1", "--retry", "4", "-f", "x.tritj"]
            .iter()
            .map(|s| s.to_string())
            .collect();
        let (rest, extra) = split(&a).unwrap();
        assert_eq!(extra, 4);
        assert_eq!(rest, vec!["127.0.0.1:1", "-f", "x.tritj"]);
        assert!(split(&["--retry".to_string()]).is_err(), "缺值要报错");
        assert_eq!(split(&[]).unwrap().1, 0, "默认不重试");
    }
}
