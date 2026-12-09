//! stdio JSON-RPC 循环：单工（默认）与有界多工两种模式。
//!
//! 单工保持老行为（一行一请求、顺序应答）。多工把解析/执行放到 N 个 worker，
//! 响应按 `id` 匹配、允许乱序；stdout 用一把锁串行化。MCP 协议不要求同序应答。
//!
//! 读行在 `fill_buf` 层做有界收集：超过 32 MiB 的行边读边丢，不会先把整行
//! 读进内存再检查。多工队列也是有界 `sync_channel`，防止读线程无限堆积请求。

use std::io::{self, BufRead, Write as IoWrite};
use std::sync::{Arc, Mutex, mpsc};
use std::thread;

use serde_json::{Value, json};

use super::Mcp;

/// 单行请求上限（32 MiB）：超过就拒绝，避免一条畸形 JSON 把进程内存打爆。
pub(crate) const MAX_LINE_BYTES: usize = 32 * 1024 * 1024;

/// worker 上限：防止 `--concurrency 1000` 直接开上千线程。
pub(crate) const MAX_WORKERS: usize = 64;

enum ReadLine {
    Eof,
    Line(String),
    TooLarge,
}

/// 顺序 stdio 服务循环。
pub fn serve<R: BufRead, W: IoWrite>(mut reader: R, mut writer: W) -> io::Result<()> {
    let server = Mcp::new();
    loop {
        match read_line_bounded(&mut reader)? {
            ReadLine::Eof => break,
            ReadLine::Line(line) => {
                if let Some(response) = process_line(&server, &line) {
                    write_response(&mut writer, &response)?;
                }
            }
            ReadLine::TooLarge => write_response(&mut writer, &too_large_response(&server))?,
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
    let workers = workers.clamp(1, MAX_WORKERS);
    if workers == 1 {
        return serve(reader, writer);
    }
    let server = Arc::new(Mcp::new());
    let writer = Arc::new(Mutex::new(writer));
    let failure: Arc<Mutex<Option<io::Error>>> = Arc::new(Mutex::new(None));
    let (tx, rx) = mpsc::sync_channel::<ReadLine>(workers * 2);
    let rx = Arc::new(Mutex::new(rx));

    thread::scope(|scope| {
        for _ in 0..workers {
            let rx = Arc::clone(&rx);
            let server = Arc::clone(&server);
            let writer = Arc::clone(&writer);
            let failure = Arc::clone(&failure);
            scope.spawn(move || {
                loop {
                    let line = {
                        let Ok(rx) = rx.lock() else {
                            return;
                        };
                        match rx.recv() {
                            Ok(line) => line,
                            Err(_) => return,
                        }
                    };
                    let response = match line {
                        ReadLine::Line(line) => process_line(&server, &line),
                        ReadLine::TooLarge => Some(too_large_response(&server)),
                        ReadLine::Eof => continue,
                    };
                    let Some(response) = response else {
                        continue;
                    };
                    let Ok(mut writer) = writer.lock() else {
                        return;
                    };
                    if let Err(error) = write_response(&mut *writer, &response) {
                        if let Ok(mut failure) = failure.lock() {
                            failure.get_or_insert(error);
                        }
                        return;
                    }
                }
            });
        }
        let mut reader = reader;
        loop {
            match read_line_bounded(&mut reader) {
                Ok(ReadLine::Eof) => break,
                Ok(line @ (ReadLine::Line(_) | ReadLine::TooLarge)) => {
                    if tx.send(line).is_err() {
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
    if line.len() > MAX_LINE_BYTES {
        return Some(too_large_response(server));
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
        "error": {"code": -32600, "message": format!("请求过大（上限 {MAX_LINE_BYTES} 字节）")}
    })
}

fn read_line_bounded<R: BufRead>(reader: &mut R) -> io::Result<ReadLine> {
    read_line_with_limit(reader, MAX_LINE_BYTES)
}

/// 有界读一行：超限后继续消费到换行，但不再保留字节。
fn read_line_with_limit<R: BufRead>(reader: &mut R, limit: usize) -> io::Result<ReadLine> {
    let mut bytes = Vec::new();
    let mut oversized = false;
    loop {
        let buffer = reader.fill_buf()?;
        if buffer.is_empty() {
            if oversized {
                return Ok(ReadLine::TooLarge);
            }
            if bytes.is_empty() {
                return Ok(ReadLine::Eof);
            }
            return finish_line(bytes);
        }
        let newline = buffer.iter().position(|byte| *byte == b'\n');
        let take = newline.map_or(buffer.len(), |position| position + 1);
        if !oversized {
            // 允许一个换行符的余量；超限后丢掉已收集内容，继续排空本行。
            if bytes.len().saturating_add(take) > limit.saturating_add(1) {
                oversized = true;
                bytes.clear();
                bytes.shrink_to_fit();
            } else {
                bytes.extend_from_slice(&buffer[..take]);
            }
        }
        reader.consume(take);
        if newline.is_some() {
            if oversized {
                return Ok(ReadLine::TooLarge);
            }
            return finish_line(bytes);
        }
    }
}

fn finish_line(mut bytes: Vec<u8>) -> io::Result<ReadLine> {
    if bytes.last() == Some(&b'\n') {
        bytes.pop();
    }
    if bytes.last() == Some(&b'\r') {
        bytes.pop();
    }
    String::from_utf8(bytes)
        .map(ReadLine::Line)
        .map_err(|error| io::Error::new(io::ErrorKind::InvalidData, error))
}

fn write_response<W: IoWrite>(writer: &mut W, response: &Value) -> io::Result<()> {
    let bytes = serde_json::to_vec(response).map_err(io::Error::other)?;
    writer.write_all(&bytes)?;
    writer.write_all(b"\n")?;
    writer.flush()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bounded_reader_discards_oversized_line() {
        let mut input = io::Cursor::new(b"ab\n0123456789\ncd\n".to_vec());
        assert!(
            matches!(read_line_with_limit(&mut input, 2), Ok(ReadLine::Line(line)) if line == "ab")
        );
        assert!(matches!(
            read_line_with_limit(&mut input, 2),
            Ok(ReadLine::TooLarge)
        ));
        assert!(
            matches!(read_line_with_limit(&mut input, 2), Ok(ReadLine::Line(line)) if line == "cd")
        );
    }
}
