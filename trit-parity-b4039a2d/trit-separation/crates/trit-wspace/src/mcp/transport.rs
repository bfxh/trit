//! 传输层：把「读一帧、写一帧」从服务循环里拆出来。
//!
//! 服务循环只认 [`FrameSource`] / [`FrameSink`]，stdio 只是其中一种实现。以后接
//! SSE / HTTP 换的是这两个 trait 的实现，`Mcp::dispatch` 与并发调度不用动。
//!
//! 读帧在 `fill_buf` 层做有界收集：超过 32 MiB 的帧边读边丢，不会先把整帧读进
//! 内存再检查。

use std::io::{self, BufRead, Write};

/// 单帧上限（32 MiB）：超过就拒绝，避免一条畸形 JSON 把进程内存打爆。
pub(crate) const MAX_FRAME_BYTES: usize = 32 * 1024 * 1024;

/// 一帧的读取结果。
pub(crate) enum Frame {
    /// 对端关闭。
    Eof,
    /// 收到一行（已去掉 CR/LF）。
    Data(String),
    /// 超过上限；调用方应回一条错误响应，然后继续读下一帧。
    TooLarge,
}

/// 请求来源：一次给一帧。
///
/// 不加 `Send`：读循环始终在调用方线程上跑（并发模式也只有这一处读 stdin），
/// `StdinLock` 这种 `!Send` 的类型才能直接用。
pub(crate) trait FrameSource {
    fn read_frame(&mut self) -> io::Result<Frame>;
}

/// 响应去向：一次收一帧，分帧方式（换行 / SSE event）由实现决定。
///
/// trait 本身不要求 `Send`：顺序模式可以拿 `&mut Vec<u8>` 这类借用当去向；
/// 并发模式在 [`serve_frames_concurrent`](super::server::serve_frames_concurrent)
/// 的调用点补 `Send + 'static`（worker 通过 `Arc<Mutex<_>>` 共享同一个去向）。
pub(crate) trait FrameSink {
    fn write_frame(&mut self, payload: &[u8]) -> io::Result<()>;
}

/// stdio 来源：一行一帧。
pub(crate) struct StdioSource<R>(pub(crate) R);

impl<R: BufRead> FrameSource for StdioSource<R> {
    fn read_frame(&mut self) -> io::Result<Frame> {
        read_frame_with_limit(&mut self.0, MAX_FRAME_BYTES)
    }
}

/// stdio 去向：一帧一行，写完即 flush（客户端按行等响应，缓冲会卡住对端）。
pub(crate) struct StdioSink<W>(pub(crate) W);

impl<W: Write> FrameSink for StdioSink<W> {
    fn write_frame(&mut self, payload: &[u8]) -> io::Result<()> {
        self.0.write_all(payload)?;
        self.0.write_all(b"\n")?;
        self.0.flush()
    }
}

/// 有界读一行：超限后继续消费到换行，但不再保留字节。
pub(crate) fn read_frame_with_limit<R: BufRead>(reader: &mut R, limit: usize) -> io::Result<Frame> {
    let mut bytes = Vec::new();
    let mut oversized = false;
    loop {
        let buffer = reader.fill_buf()?;
        if buffer.is_empty() {
            if oversized {
                return Ok(Frame::TooLarge);
            }
            if bytes.is_empty() {
                return Ok(Frame::Eof);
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
                return Ok(Frame::TooLarge);
            }
            return finish_line(bytes);
        }
    }
}

fn finish_line(mut bytes: Vec<u8>) -> io::Result<Frame> {
    if bytes.last() == Some(&b'\n') {
        bytes.pop();
    }
    if bytes.last() == Some(&b'\r') {
        bytes.pop();
    }
    String::from_utf8(bytes)
        .map(Frame::Data)
        .map_err(|error| io::Error::new(io::ErrorKind::InvalidData, error))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bounded_reader_discards_oversized_line() {
        let mut input = io::Cursor::new(b"ab\n0123456789\ncd\n".to_vec());
        assert!(
            matches!(read_frame_with_limit(&mut input, 2), Ok(Frame::Data(line)) if line == "ab")
        );
        assert!(matches!(
            read_frame_with_limit(&mut input, 2),
            Ok(Frame::TooLarge)
        ));
        assert!(
            matches!(read_frame_with_limit(&mut input, 2), Ok(Frame::Data(line)) if line == "cd")
        );
    }

    #[test]
    fn stdio_sink_frames_with_newline_and_flushes() {
        struct FlushSpy {
            bytes: Vec<u8>,
            flushes: usize,
        }
        impl Write for FlushSpy {
            fn write(&mut self, buf: &[u8]) -> io::Result<usize> {
                self.bytes.extend_from_slice(buf);
                Ok(buf.len())
            }
            fn flush(&mut self) -> io::Result<()> {
                self.flushes += 1;
                Ok(())
            }
        }
        let mut sink = StdioSink(FlushSpy {
            bytes: Vec::new(),
            flushes: 0,
        });
        sink.write_frame(b"{\"a\":1}").expect("write");
        sink.write_frame(b"{}").expect("write");
        assert_eq!(sink.0.bytes, b"{\"a\":1}\n{}\n");
        assert_eq!(sink.0.flushes, 2, "每帧都要 flush，否则客户端一直等");
    }
}
