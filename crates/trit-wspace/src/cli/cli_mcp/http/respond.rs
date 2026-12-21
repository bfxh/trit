//! MCP HTTP 响应写出：整个响应共享一个总期限，慢读客户端不能靠逐次写超时长期占住线程。

use std::io::{self, Write};
use std::net::TcpStream;
use std::time::{Duration, Instant};

use super::request::REQUEST_WAIT;

pub(super) trait TimedWrite: Write {
    fn set_write_timeout(&mut self, timeout: Option<Duration>) -> io::Result<()>;
}

impl TimedWrite for TcpStream {
    fn set_write_timeout(&mut self, timeout: Option<Duration>) -> io::Result<()> {
        TcpStream::set_write_timeout(self, timeout)
    }
}

pub(super) fn respond(
    stream: &mut TcpStream,
    status: u16,
    extra: &[(&str, &str)],
    body: &[u8],
) -> io::Result<()> {
    respond_within(stream, status, extra, body, REQUEST_WAIT)
}

pub(super) fn respond_within<W: TimedWrite>(
    stream: &mut W,
    status: u16,
    extra: &[(&str, &str)],
    body: &[u8],
    budget: Duration,
) -> io::Result<()> {
    let deadline = Instant::now() + budget;
    let mut head = format!(
        "HTTP/1.1 {status} {}\r\nContent-Length: {}\r\nConnection: close\r\n",
        super::reason(status),
        body.len()
    );
    if !body.is_empty() {
        head.push_str("Content-Type: application/json\r\n");
    }
    for (name, value) in extra {
        head.push_str(&format!("{name}: {value}\r\n"));
    }
    write_all_until(stream, head.as_bytes(), deadline)?;
    write_all_until(stream, b"\r\n", deadline)?;
    write_all_until(stream, body, deadline)
}

fn write_all_until<W: TimedWrite>(
    stream: &mut W,
    mut bytes: &[u8],
    deadline: Instant,
) -> io::Result<()> {
    while !bytes.is_empty() {
        let left = deadline.saturating_duration_since(Instant::now());
        if left.is_zero() {
            return Err(io::Error::new(io::ErrorKind::TimedOut, "响应写出超时"));
        }
        stream.set_write_timeout(Some(left))?;
        match stream.write(bytes) {
            Ok(0) => {
                return Err(io::Error::new(io::ErrorKind::WriteZero, "响应写出提前结束"));
            }
            Ok(written) => bytes = &bytes[written..],
            Err(error) if error.kind() == io::ErrorKind::Interrupted => {}
            Err(error) => return Err(error),
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use std::io::{self, Write};
    use std::thread;
    use std::time::{Duration, Instant};

    use super::{TimedWrite, respond_within};

    struct SlowSocket {
        chunk: usize,
        delay: Duration,
        max_timeout: Duration,
    }

    impl Write for SlowSocket {
        fn write(&mut self, bytes: &[u8]) -> io::Result<usize> {
            thread::sleep(self.delay);
            Ok(bytes.len().min(self.chunk))
        }

        fn flush(&mut self) -> io::Result<()> {
            Ok(())
        }
    }

    impl TimedWrite for SlowSocket {
        fn set_write_timeout(&mut self, timeout: Option<Duration>) -> io::Result<()> {
            self.max_timeout = self.max_timeout.max(timeout.unwrap_or_default());
            Ok(())
        }
    }

    #[test]
    fn r151_response_write_has_total_deadline() {
        let mut socket = SlowSocket {
            chunk: 16,
            delay: Duration::from_millis(25),
            max_timeout: Duration::ZERO,
        };
        let body = vec![b'x'; 160];
        let started = Instant::now();
        let result = respond_within(&mut socket, 200, &[], &body, Duration::from_millis(80));
        assert!(
            matches!(
                result.map_err(|error| error.kind()),
                Err(io::ErrorKind::TimedOut)
            ),
            "慢读客户端应耗尽总期限"
        );
        assert!(
            socket.max_timeout <= Duration::from_millis(80),
            "每次写超时不得超过剩余预算：{:?}",
            socket.max_timeout
        );
        assert!(started.elapsed() >= Duration::from_millis(80));
    }
}
