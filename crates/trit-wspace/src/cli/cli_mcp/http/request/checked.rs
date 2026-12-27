//! 请求读取的头级预检入口：在读请求体之前运行调用方校验，拒绝无效来源/路由/会话。

use super::super::MAX_BODY;
use super::body::{BodyBudget, read_body};
use super::deadline::Deadline;
use super::read_head::read_head;
use super::{REQUEST_WAIT, Rejected, Request, reject};
use std::net::TcpStream;

pub(crate) fn read_request_checked<F>(
    stream: &mut TcpStream,
    bodies: &BodyBudget,
    check: F,
) -> Result<Request, Rejected>
where
    F: FnOnce(&str, &str, &[(String, String)]) -> Result<(), Rejected>,
{
    let deadline = Deadline::after(REQUEST_WAIT);
    let (method, target, headers, content_length, initial) = read_head(stream, &deadline)?;
    if content_length > MAX_BODY {
        return Err(reject(413, "请求体过大"));
    }
    let path = target
        .split(['?', '#'])
        .next()
        .unwrap_or(&target)
        .to_string();
    check(&method, &path, &headers)?;
    if method != "POST" {
        return Ok(Request {
            method,
            headers,
            body: Vec::new(),
            _permit: None,
        });
    }
    let (body, permit) = read_body(stream, &deadline, initial, content_length, Some(bodies))?;
    Ok(Request {
        method,
        headers,
        body,
        _permit: permit,
    })
}
