//! JSON-RPC 服务循环：单工（默认）与有界多工两种模式。
//!
//! 循环只跟 `FrameSource` / `FrameSink` 打交道，stdio 那套在 `transport` 里
//! （`#[path]` 挂在下面，`mcp.rs` 不再多一行 `mod`）。换传输只换实现；单工保持
//! 老行为（一帧一请求、顺序应答），多工把解析/执行放到 N 个 worker，响应按 `id`
//! 匹配、允许乱序，写入用一把锁串行化。MCP 协议不要求同序应答。

use std::io::{self, BufRead, Write as IoWrite};
use std::sync::{Arc, Mutex, mpsc};
use std::thread;

use serde_json::{Value, json};

use super::Mcp;

#[path = "transport.rs"]
mod transport;

use transport::{Frame, FrameSink, FrameSource, StdioSink, StdioSource};

/// worker 上限：防止 `--concurrency 1000` 直接开上千线程。
pub(crate) const MAX_WORKERS: usize = 64;

/// 顺序 stdio 服务循环。
pub fn serve<R: BufRead, W: IoWrite>(reader: R, writer: W) -> io::Result<()> {
    serve_frames(StdioSource(reader), StdioSink(writer))
}

/// 顺序服务循环：传输无关。
pub(crate) fn serve_frames<S: FrameSource, T: FrameSink>(
    mut source: S,
    mut sink: T,
) -> io::Result<()> {
    let server = Mcp::new();
    loop {
        match source.read_frame()? {
            Frame::Eof => break,
            Frame::Data(line) => {
                if let Some(response) = process_line(&server, &line) {
                    emit(&mut sink, &response)?;
                }
            }
            Frame::TooLarge => emit(&mut sink, &too_large_response(&server))?,
        }
    }
    Ok(())
}

/// 有界多工 stdio 服务循环；`workers` 小于 2 时退化为顺序模式。
pub fn serve_concurrent<R, W>(reader: R, writer: W, workers: usize) -> io::Result<()>
where
    R: BufRead,
    W: IoWrite + Send + 'static,
{
    serve_frames_concurrent(StdioSource(reader), StdioSink(writer), workers)
}

/// 有界多工服务循环：传输无关。
///
/// `T` 要 `Send + 'static`：多个 worker 通过 `Arc<Mutex<T>>` 往同一处写。`S` 不
/// 要 `Send`——读循环始终在调用方线程上跑。
pub(crate) fn serve_frames_concurrent<S, T>(
    mut source: S,
    sink: T,
    workers: usize,
) -> io::Result<()>
where
    S: FrameSource,
    T: FrameSink + Send + 'static,
{
    let workers = workers.clamp(1, MAX_WORKERS);
    if workers == 1 {
        return serve_frames(source, sink);
    }
    let server = Arc::new(Mcp::new());
    let sink = Arc::new(Mutex::new(sink));
    let failure: Arc<Mutex<Option<io::Error>>> = Arc::new(Mutex::new(None));
    let (tx, rx) = mpsc::sync_channel::<Frame>(workers * 2);
    let rx = Arc::new(Mutex::new(rx));

    thread::scope(|scope| {
        for _ in 0..workers {
            let rx = Arc::clone(&rx);
            let server = Arc::clone(&server);
            let sink = Arc::clone(&sink);
            let failure = Arc::clone(&failure);
            scope.spawn(move || {
                loop {
                    let frame = {
                        let Ok(rx) = rx.lock() else {
                            return;
                        };
                        match rx.recv() {
                            Ok(frame) => frame,
                            Err(_) => return,
                        }
                    };
                    let response = match frame {
                        Frame::Data(line) => process_line(&server, &line),
                        Frame::TooLarge => Some(too_large_response(&server)),
                        Frame::Eof => continue,
                    };
                    let Some(response) = response else {
                        continue;
                    };
                    let Ok(mut sink) = sink.lock() else {
                        return;
                    };
                    if let Err(error) = emit(&mut *sink, &response) {
                        if let Ok(mut failure) = failure.lock() {
                            failure.get_or_insert(error);
                        }
                        return;
                    }
                }
            });
        }
        loop {
            match source.read_frame() {
                Ok(Frame::Eof) => break,
                Ok(frame) => {
                    if tx.send(frame).is_err() {
                        break;
                    }
                }
                Err(error) => {
                    if let Ok(mut failure) = failure.lock() {
                        failure.get_or_insert(error);
                    }
                    break;
                }
            }
        }
        drop(tx);
    });

    match failure.lock() {
        Ok(mut failure) => match failure.take() {
            Some(error) => Err(error),
            None => Ok(()),
        },
        Err(_) => Ok(()),
    }
}

fn process_line(server: &Mcp, line: &str) -> Option<Value> {
    if line.trim().is_empty() {
        return None;
    }
    let request: Value = match serde_json::from_str(line) {
        Ok(value) => value,
        Err(error) => {
            server.note_parse_error();
            return Some(json!({
                "jsonrpc": "2.0", "id": Value::Null,
                "error": {"code": -32700, "message": format!("JSON 解析失败：{error}")}
            }));
        }
    };
    server.dispatch(&request)
}

fn too_large_response(server: &Mcp) -> Value {
    server.note_parse_error();
    json!({
        "jsonrpc": "2.0", "id": Value::Null,
        "error": {
            "code": -32600,
            "message": format!("请求过大（上限 {} 字节）", transport::MAX_FRAME_BYTES)
        }
    })
}

fn emit<T: FrameSink>(sink: &mut T, response: &Value) -> io::Result<()> {
    let bytes = serde_json::to_vec(response).map_err(io::Error::other)?;
    sink.write_frame(&bytes)
}

#[cfg(test)]
#[path = "server_tests.rs"]
mod tests;
