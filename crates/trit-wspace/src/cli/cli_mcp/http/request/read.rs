//! 从 TCP 连接读取并解析一个 HTTP/1.1 请求；整个读取过程共享一个总期限。

use std::net::TcpStream;
use std::time::Duration;

use super::super::MAX_BODY;
use super::body::{BodyBudget, read_body};
use super::deadline::Deadline;
use super::read_head::read_head;
use super::{REQUEST_WAIT, Rejected, Request, reject};

pub(crate) fn read_request(
    stream: &mut TcpStream,
    bodies: &BodyBudget,
) -> Result<Request, Rejected> {
    read_request_within_budget(stream, REQUEST_WAIT, Some(bodies))
}

pub(super) fn read_request_within_budget(
    stream: &mut TcpStream,
    budget: Duration,
    bodies: Option<&BodyBudget>,
) -> Result<Request, Rejected> {
    let deadline = Deadline::after(budget);
    let (method, target, headers, content_length, initial) = read_head(stream, &deadline)?;
    if content_length > MAX_BODY {
        return Err(reject(413, "请求体过大"));
    }
    let path = target
        .split(['?', '#'])
        .next()
        .unwrap_or(&target)
        .to_string();
    if method != "POST" {
        return Ok(Request {
            method,
            path,
            headers,
            body: Vec::new(),
            _permit: None,
        });
    }
    let (body, permit) = read_body(stream, &deadline, initial, content_length, bodies)?;
    Ok(Request {
        method,
        path,
        headers,
        body,
        _permit: permit,
    })
}
