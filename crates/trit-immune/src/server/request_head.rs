//! HTTP 请求头解析入口：拒绝重复/非法 Content-Length 与未实现的 Transfer-Encoding，
//! 避免校验器与后端对请求边界理解不一致（请求走私/截断）。

pub(super) struct RequestHead {
    pub(super) method: String,
    pub(super) target: String,
    pub(super) content_length: usize,
    pub(super) headers: Vec<(String, String)>,
}

#[path = "request_parse.rs"]
mod parse;

pub(super) use parse::parse;
