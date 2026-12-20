//! 从 TCP 连接读取并解析一个 HTTP/1.1 请求；整个读取过程共享一个总期限。

use std::net::TcpStream;
use std::time::Duration;

use super::super::{MAX_BODY, MAX_HEAD};
use super::deadline::Deadline;
use super::{REQUEST_WAIT, Rejected, Request, find, parse_head, reject};

pub(crate) fn read_request(stream: &mut TcpStream) -> Result<Request, Rejected> {
    read_request_within(stream, REQUEST_WAIT)
}

pub(crate) fn read_request_within(
    stream: &mut TcpStream,
    budget: Duration,
) -> Result<Request, Rejected> {
    let deadline = Deadline::after(budget);
    let mut buffer = Vec::new();
    let mut chunk = [0u8; 4096];
    let head_end = loop {
        if let Some(position) = find(&buffer, b"\r\n\r\n") {
            break position + 4;
        }
        if buffer.len() > MAX_HEAD {
            return Err(reject(431, "请求头过大"));
        }
        let read = deadline.read(stream, &mut chunk)?;
        if read == 0 {
            return Err(reject(400, "连接提前关闭"));
        }
        buffer.extend_from_slice(&chunk[..read]);
    };
    if head_end > MAX_HEAD {
        return Err(reject(431, "请求头过大"));
    }
    let head = std::str::from_utf8(&buffer[..head_end])
        .map_err(|_| reject(400, "请求头不是合法 UTF-8"))?;
    let (method, target, headers, content_length) = parse_head(head)?;
    if content_length > MAX_BODY {
        return Err(reject(413, "请求体过大"));
    }
    let mut body = buffer[head_end..].to_vec();
    while body.len() < content_length {
        let read = deadline.read(stream, &mut chunk)?;
        if read == 0 {
            return Err(reject(400, "请求体不完整"));
        }
        body.extend_from_slice(&chunk[..read]);
    }
    body.truncate(content_length);
    let path = target
        .split(['?', '#'])
        .next()
        .unwrap_or(&target)
        .to_string();
    Ok(Request {
        method,
        path,
        headers,
        body,
    })
}
