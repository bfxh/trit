//! 读取并解析 MCP HTTP 请求头；请求体字节留给后续按方法决定是否读取。

use std::net::TcpStream;

use super::super::MAX_HEAD;
use super::deadline::Deadline;
use super::head::parse_head;
use super::{Rejected, find, reject};

pub(super) type Parsed = (String, String, Vec<(String, String)>, usize, Vec<u8>);

pub(super) fn read_head(stream: &mut TcpStream, deadline: &Deadline) -> Result<Parsed, Rejected> {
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
    Ok((
        method,
        target,
        headers,
        content_length,
        buffer[head_end..].to_vec(),
    ))
}
