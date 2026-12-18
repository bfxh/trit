//! HTTP 监听与连接处理（从 `server`/`fleet_server` 抽出的共用层，控制行数预算）：每连接一线程，**先做写端点 PSK 认证**，再交给纯函数路由表；交付前先给状态锁解毒（见 `handle`）。

mod handle;

use std::io;
use std::net::{SocketAddr, TcpListener};
use std::sync::{Arc, RwLock};

use handle::handle;

/// 起监听循环（每连接一线程）。`route` 是纯函数路由表（单仓的 `route` 或 fleet 的
/// `route_fleet`）。返回实际绑定地址。
pub(crate) fn serve<S, F>(
    addr: SocketAddr,
    psk: Option<Arc<[u8]>>,
    state: Arc<RwLock<S>>,
    route: F,
) -> io::Result<SocketAddr>
where
    S: Send + Sync + 'static,
    F: Fn(&RwLock<S>, &str, &str, &[(String, String)], &str) -> (u16, String)
        + Clone
        + Send
        + Sync
        + 'static,
{
    if let Some(key) = psk.as_deref() {
        crate::auth::check_psk(key).map_err(|why| {
            io::Error::new(
                io::ErrorKind::InvalidInput,
                format!("写端点 PSK 配置非法：{why}"),
            )
        })?;
    }
    let listener = TcpListener::bind(addr)?;
    let bound = listener.local_addr()?;
    super::conn::serve(listener, move |mut stream: std::net::TcpStream| {
        let _ = handle(&mut stream, &state, psk.as_deref(), &route);
    })?;
    Ok(bound)
}
