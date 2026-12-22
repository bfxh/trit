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
    respond_within(
        stream,
        status,
        extra,
        body,
        "application/json",
        REQUEST_WAIT,
    )
}

pub(super) fn respond_text(
    stream: &mut TcpStream,
    status: u16,
    extra: &[(&str, &str)],
    body: &[u8],
) -> io::Result<()> {
    respond_within(
        stream,
        status,
        extra,
        body,
        "text/plain; charset=utf-8",
        REQUEST_WAIT,
    )
}

pub(super) fn respond_auto(
    stream: &mut TcpStream,
    status: u16,
    extra: &[(&str, &str)],
    body: &[u8],
) -> io::Result<()> {
    if matches!(body.first(), Some(b'{' | b'[')) {
        respond(stream, status, extra, body)
    } else {
        respond_text(stream, status, extra, body)
    }
}

pub(super) fn respond_within<W: TimedWrite>(
    stream: &mut W,
    status: u16,
    extra: &[(&str, &str)],
    body: &[u8],
    content_type: &str,
    budget: Duration,
) -> io::Result<()> {
    let deadline = Instant::now() + budget;
    let mut head = format!("HTTP/1.1 {status} {}\r\n", super::reason(status));
    if status != 204 {
        head.push_str(&format!("Content-Length: {}\r\n", body.len()));
    }
    head.push_str("Connection: close\r\n");
    if !body.is_empty() {
        head.push_str(&format!("Content-Type: {content_type}\r\n"));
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
#[path = "respond_tests.rs"]
mod tests;
