//! HTTP 头与请求体的严格 UTF-8 解码：拒绝非法字节，不再用 lossy 替换掩盖畸形输入。

use std::io;

pub(crate) fn head(bytes: &[u8]) -> io::Result<String> {
    std::str::from_utf8(bytes)
        .map(str::to_owned)
        .map_err(|_| io::Error::new(io::ErrorKind::InvalidData, "请求头不是合法 UTF-8"))
}

pub(crate) fn body(bytes: Vec<u8>) -> io::Result<String> {
    String::from_utf8(bytes)
        .map_err(|_| io::Error::new(io::ErrorKind::InvalidData, "请求体不是合法 UTF-8"))
}

#[cfg(test)]
mod tests {
    use super::{body, head};

    #[test]
    fn rejects_non_utf8_head_and_body() {
        assert!(head(b"POST / HTTP/1.1\r\nX-A: \xff\r\n\r\n").is_err());
        assert!(body(b"\xff".to_vec()).is_err());
    }

    #[test]
    fn accepts_valid_utf8() {
        assert_eq!(
            head("GET / HTTP/1.1\r\n\r\n".as_bytes()).unwrap(),
            "GET / HTTP/1.1\r\n\r\n"
        );
        assert_eq!(body("你好".as_bytes().to_vec()).unwrap(), "你好");
    }
}
