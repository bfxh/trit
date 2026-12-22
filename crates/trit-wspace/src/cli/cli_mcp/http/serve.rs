//! MCP HTTP 接受循环与连接槽生命周期（从 `http.rs` 拆出，控制单文件行数）。

use std::io;
use std::net::{TcpListener, TcpStream};
use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::thread;

use super::request::REQUEST_WAIT;
use super::{BodyBudget, MAX_CONNS, Sessions, configure_stream, handle, respond_text};

/// 瞬时 accept 错误（被信号打断或对端在握手时中止）不应终止监听循环。
fn transient(error: &io::Error) -> bool {
    matches!(
        error.kind(),
        io::ErrorKind::Interrupted
            | io::ErrorKind::ConnectionAborted
            | io::ErrorKind::ConnectionReset
    )
}

/// 连接槽的 RAII 归还：处理线程正常退出、提前返回或 unwind panic 都会归还槽位。
struct LiveGuard(Arc<AtomicUsize>);

impl Drop for LiveGuard {
    fn drop(&mut self) {
        self.0.fetch_sub(1, Ordering::AcqRel);
    }
}

pub(super) fn serve_on(listener: TcpListener) -> Result<(), String> {
    serve_incoming(listener.incoming(), MAX_CONNS, handle)
}

/// 接受循环本体：便于用可控 iterator / handler 注入瞬时 accept 错误与 panic 回归。
pub(super) fn serve_incoming<I, H>(incoming: I, limit: usize, handler: H) -> Result<(), String>
where
    I: Iterator<Item = io::Result<TcpStream>>,
    H: Fn(&mut TcpStream, &Sessions, &BodyBudget) -> io::Result<()> + Clone + Send + 'static,
{
    let sessions = Arc::new(Sessions::default());
    let bodies = BodyBudget::new();
    let live = Arc::new(AtomicUsize::new(0));
    for stream in incoming {
        let mut stream = match stream {
            Ok(stream) => stream,
            Err(error) if transient(&error) => continue,
            Err(error) => return Err(format!("accept 失败：{error}")),
        };
        if live.fetch_add(1, Ordering::AcqRel) >= limit {
            live.fetch_sub(1, Ordering::AcqRel);
            let _ = respond_text(&mut stream, 503, &[], b"too many connections");
            continue;
        }
        let slot = LiveGuard(Arc::clone(&live));
        if configure_stream(&stream, REQUEST_WAIT).is_err() {
            continue;
        }
        let sessions = Arc::clone(&sessions);
        let bodies = bodies.clone();
        let handler = handler.clone();
        let _ = thread::Builder::new().spawn(move || {
            let _slot = slot;
            let _ = handler(&mut stream, &sessions, &bodies);
        });
    }
    Ok(())
}
