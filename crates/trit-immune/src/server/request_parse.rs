//! HTTP 请求头解析实现：只接受 HTTP/1.1 单空格请求行、合法头名、唯一十进制
//! Content-Length，拒绝折叠行/畸形头/Transfer-Encoding。

use std::io;

use super::RequestHead;

fn invalid(message: impl Into<String>) -> io::Error {
    io::Error::new(io::ErrorKind::InvalidData, message.into())
}

fn is_token_byte(byte: u8) -> bool {
    byte.is_ascii_alphanumeric() || b"!#$%&'*+-.^_`|~".contains(&byte)
}

pub(crate) fn parse(head: &str) -> io::Result<RequestHead> {
    let mut lines = head.split("\r\n");
    let request_line = lines.next().unwrap_or("");
    let parts: Vec<&str> = request_line.split(' ').collect();
    if parts.len() != 3 || parts.iter().any(|part| part.is_empty()) {
        return Err(invalid("非法请求行"));
    }
    let (method, target, version) = (parts[0], parts[1], parts[2]);
    if !method.bytes().all(is_token_byte)
        || !target.starts_with('/')
        || target.bytes().any(|byte| byte <= 0x20 || byte == 0x7f)
        || version != "HTTP/1.1"
    {
        return Err(invalid("非法请求行"));
    }
    let mut content_length: Option<usize> = None;
    let mut headers: Vec<(String, String)> = Vec::new();
    for line in lines {
        if line.is_empty() {
            break;
        }
        let Some((name, raw_value)) = line.split_once(':') else {
            return Err(invalid("请求头缺少冒号或存在折叠行"));
        };
        if name.is_empty() || !name.bytes().all(is_token_byte) {
            return Err(invalid("非法请求头名"));
        }
        let value = raw_value.trim_matches([' ', '\t']);
        if value
            .bytes()
            .any(|byte| (byte < 0x20 && byte != b'\t') || byte == 0x7f)
        {
            return Err(invalid("请求头值含控制字符"));
        }
        if name.eq_ignore_ascii_case("content-length") {
            if content_length.is_some() {
                return Err(invalid("重复的 Content-Length"));
            }
            if value.is_empty() || !value.bytes().all(|byte| byte.is_ascii_digit()) {
                return Err(invalid(format!("Content-Length 非法：{value}")));
            }
            let parsed = value
                .parse::<usize>()
                .map_err(|_| invalid(format!("Content-Length 非法：{value}")))?;
            content_length = Some(parsed);
        } else if name.eq_ignore_ascii_case("transfer-encoding") {
            return Err(invalid("不支持 Transfer-Encoding"));
        }
        headers.push((name.to_string(), value.to_string()));
    }
    Ok(RequestHead {
        method: method.to_string(),
        target: target.to_string(),
        content_length: content_length.unwrap_or(0),
        headers,
    })
}

#[cfg(test)]
#[path = "request_parse_tests.rs"]
mod tests;
