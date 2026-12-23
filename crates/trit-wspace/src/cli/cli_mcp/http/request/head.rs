//! MCP HTTP 请求头解析：严格请求行、唯一 Content-Length 与头条目上限。

use super::{Rejected, reject};
#[rustfmt::skip] #[path = "headers.rs"] mod headers;
/// 请求头条目上限：64 KiB 总量下仍可切出上万条碎片头，限制条目数避免逐条堆分配放大。
pub(crate) const MAX_HEADERS: usize = 128;

fn is_token_byte(byte: u8) -> bool {
    byte.is_ascii_alphanumeric() || b"!#$%&'*+-.^_`|~".contains(&byte)
}

pub(super) type Head = (String, String, Vec<(String, String)>, usize);

#[rustfmt::skip] pub(super) fn parse_head(head: &str) -> Result<Head, Rejected> {
    let mut lines = head.split("\r\n");
    let request_line = lines.next().unwrap_or("");
    let parts: Vec<&str> = request_line.split(' ').collect();
    if parts.len() != 3 || parts.iter().any(|part| part.is_empty()) {
        return Err(reject(400, "请求行必须是 method SP target SP HTTP/1.1"));
    }
    let (method, target, version) = (parts[0], parts[1], parts[2]);
    if !method.bytes().all(is_token_byte)
        || !target.starts_with('/')
        || target.bytes().any(|byte| byte <= 0x20 || byte == 0x7f)
        || version != "HTTP/1.1"
    {
        return Err(reject(400, "非法请求行"));
    }
    let mut content_length: Option<usize> = None;
    let mut headers: Vec<(String, String)> = Vec::new();
    for line in lines {
        if line.is_empty() {
            break;
        }
        if headers.len() >= MAX_HEADERS {
            return Err(reject(431, format!("请求头数量超过上限 {MAX_HEADERS}")));
        }
        let Some((name, raw_value)) = line.split_once(':') else {
            return Err(reject(400, "请求头缺少冒号或存在折叠行"));
        };
        if name.is_empty() || !name.bytes().all(is_token_byte) {
            return Err(reject(400, "非法请求头名"));
        }
        let value = raw_value.trim_matches([' ', '\t']);
        if value
            .bytes()
            .any(|byte| (byte < 0x20 && byte != b'\t') || byte == 0x7f)
        {
            return Err(reject(400, "请求头值含控制字符"));
        }
        headers::check_line(&headers, name, value)?;
        if name.eq_ignore_ascii_case("content-length") {
            if content_length.is_some() {
                return Err(reject(400, "重复的 Content-Length"));
            }
            if value.is_empty() || !value.bytes().all(|byte| byte.is_ascii_digit()) {
                return Err(reject(400, "Content-Length 非法"));
            }
            let length = value.parse::<usize>().map_err(|_| reject(400, "Content-Length 非法"))?;
            content_length = Some(length);
        } else if name.eq_ignore_ascii_case("transfer-encoding") {
            return Err(reject(411, "只接受带 Content-Length 的请求"));
        }
        headers.push((name.to_string(), value.to_string()));
    }
    headers::check_end(&headers)?;
    let method = method.to_ascii_uppercase();
    if method == "POST" && content_length.is_none() {
        return Err(reject(411, "只接受带 Content-Length 的请求"));
    }
    Ok((method, target.to_string(), headers, content_length.unwrap_or(0)))
}
