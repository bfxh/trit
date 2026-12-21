//! MCP HTTP 请求读取总期限：每次 `read` 只能用截止时间前的剩余预算。

use std::io;
use std::net::TcpStream;
use std::time::{Duration, Instant};

use super::{Rejected, reject};

pub(super) struct Deadline {
    at: Instant,
}

impl Deadline {
    pub(super) fn after(budget: Duration) -> Self {
        Self {
            at: Instant::now() + budget,
        }
    }

    pub(super) fn read(&self, stream: &mut TcpStream, buf: &mut [u8]) -> Result<usize, Rejected> {
        let left = self.at.saturating_duration_since(Instant::now());
        if left.is_zero() {
            return Err(reject(408, "请求读取超时"));
        }
        stream
            .set_read_timeout(Some(left))
            .map_err(super::io_rejected)?;
        match std::io::Read::read(stream, buf) {
            Ok(read) => Ok(read),
            Err(error)
                if matches!(
                    error.kind(),
                    io::ErrorKind::TimedOut | io::ErrorKind::WouldBlock
                ) =>
            {
                Err(reject(408, "请求读取超时"))
            }
            Err(error) => Err(super::io_rejected(error)),
        }
    }
}

#[cfg(test)]
mod tests {
    use std::io::Write;
    use std::net::{TcpListener, TcpStream};
    use std::sync::mpsc;
    use std::thread;
    use std::time::{Duration, Instant};

    use super::super::read::read_request_within_budget;

    #[test]
    fn r147_request_read_has_total_deadline() {
        let listener = TcpListener::bind("127.0.0.1:0").expect("bind");
        let addr = listener.local_addr().expect("addr");
        let (sender, receiver) = mpsc::channel();
        let worker = thread::spawn(move || {
            let (mut server, _) = listener.accept().expect("accept");
            let started = Instant::now();
            let status = read_request_within_budget(&mut server, Duration::from_millis(180), None)
                .err()
                .map(|rejected| rejected.status);
            sender.send((status, started.elapsed())).expect("send");
        });
        let mut client = TcpStream::connect(addr).expect("connect");
        for byte in b"POST /mcp HTTP/1.1\r\nHost: localhost\r\n" {
            if client.write_all(&[*byte]).is_err() {
                break;
            }
            thread::sleep(Duration::from_millis(40));
        }
        drop(client);
        let (status, elapsed) = receiver
            .recv_timeout(Duration::from_secs(2))
            .expect("总期限必须让慢速滴流请求在预算内结束");
        worker.join().expect("join");
        assert_eq!(status, Some(408), "慢速滴流请求应按 408 超时拒绝");
        assert!(elapsed >= Duration::from_millis(100), "{elapsed:?}");
        assert!(elapsed < Duration::from_secs(1), "{elapsed:?}");
    }
}
