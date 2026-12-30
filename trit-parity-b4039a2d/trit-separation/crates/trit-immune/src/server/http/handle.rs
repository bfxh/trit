//! 单请求处理：读请求 → 写端点鉴权 → 路由 → 响应（从 `http` 拆出控制行数预算）。

use std::io::{self, Write};
use std::net::TcpStream;
use std::sync::RwLock;

use super::super::auth::authorize_write;
use super::super::{format_response, read_request};

pub(super) fn handle<S, F>(
    stream: &mut TcpStream,
    state: &RwLock<S>,
    psk: Option<&[u8]>,
    route: &F,
) -> io::Result<()>
where
    F: Fn(&RwLock<S>, &str, &str, &[(String, String)], &str) -> (u16, String),
{
    state.clear_poison(); // 上一次请求若在持锁时 panic（run_guarded 吞掉），锁已中毒；此处解毒，否则此后每个请求都在 `.expect("锁中毒")` 处 panic = 永久静默 DoS
    let (method, path, query, headers, body) = read_request(stream)?;
    let (status, text) = match authorize_write(psk, &method, &path, &headers) {
        Err((s, t)) => (s, t),
        Ok(()) => route(state, &method, &path, &query, &body),
    };
    stream.write_all(format_response(status, &text).as_bytes())
}
