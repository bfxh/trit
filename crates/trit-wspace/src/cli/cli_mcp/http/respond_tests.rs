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
    let result = respond_within(
        &mut socket,
        200,
        &[],
        &body,
        "application/json",
        Duration::from_millis(80),
    );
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
