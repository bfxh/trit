//! HTTP 请求头解析：拒绝重复/非法 Content-Length 与未实现的 Transfer-Encoding，
//! 避免校验器与后端对请求边界理解不一致（请求走私/截断）。

use std::io;

pub(super) struct RequestHead {
    pub(super) method: String,
    pub(super) target: String,
    pub(super) content_length: usize,
    pub(super) headers: Vec<(String, String)>,
}

fn invalid(message: impl Into<String>) -> io::Error {
    io::Error::new(io::ErrorKind::InvalidData, message.into())
}

pub(super) fn parse(head: &str) -> io::Result<RequestHead> {
    let mut lines = head.split("\r\n");
    let mut parts = lines.next().unwrap_or("").split_whitespace();
    let method = parts.next().unwrap_or("").to_string();
    let target = parts.next().unwrap_or("").to_string();
    let mut content_length: Option<usize> = None;
    let mut headers: Vec<(String, String)> = Vec::new();
    for line in lines {
        let Some((k, v)) = line.split_once(':') else {
            continue;
        };
        let (k, v) = (k.trim().to_string(), v.trim().to_string());
        if k.eq_ignore_ascii_case("content-length") {
            let parsed = v
                .parse::<usize>()
                .map_err(|_| invalid(format!("Content-Length 非法：{v}")))?;
            if content_length.replace(parsed).is_some() {
                return Err(invalid("重复的 Content-Length"));
            }
        } else if k.eq_ignore_ascii_case("transfer-encoding") {
            return Err(invalid("不支持 Transfer-Encoding"));
        }
        headers.push((k, v));
    }
    Ok(RequestHead {
        method,
        target,
        content_length: content_length.unwrap_or(0),
        headers,
    })
}
