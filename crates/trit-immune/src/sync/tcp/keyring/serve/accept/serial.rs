//! 串行 accept 循环（从 `accept.rs` 拆出，原文件在 module budget 台账上限内）。

use super::super::handle_stream;
use super::retry::accept;
use crate::sync::tcp::Mode;
use crate::Journal;
use std::io;
use std::net::TcpListener;

/// 串行接连接：`max == 0` 表示一直转到进程被中断，返回实际接进来处理过的连接数（含坏连接）。
///
/// 单条连接出错（非法帧、验签失败、超时等）只记一行并继续接下一个，不能把常驻服务打挂；
/// 只有 `accept` 本身连续失败到上限才向上返回 `Err`。
pub fn serve_forever(
    listener: &TcpListener,
    local: &mut Journal,
    mode: Mode<'_>,
    max: usize,
) -> io::Result<usize> {
    let mut done = 0usize;
    while max == 0 || done < max {
        let (mut stream, peer) = accept(listener)?;
        done += 1;
        match handle_stream(&mut stream, local, mode) {
            Ok(outcome) => println!("  ← {peer} 合并后 {} 条", outcome.canonical.len()),
            Err(error) => println!("  ! {peer} 连接失败：{error}"),
        }
    }
    Ok(done)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::sync::tcp::pull_delta;
    use std::io::Write;
    use std::net::TcpStream;

    #[test]
    fn bad_peer_does_not_terminate_serial_server() {
        let base = std::env::temp_dir().join(format!(
            "trit-sync-serial-resilience-{}",
            std::process::id()
        ));
        let _ = std::fs::remove_dir_all(&base);
        std::fs::create_dir_all(&base).unwrap();
        let main_path = base.join("main.tritj");
        let copy_path = base.join("copy.tritj");
        let main = Journal::create_as(&main_path, "main", 1).unwrap();
        main.into_dag().unwrap();
        std::fs::copy(&main_path, &copy_path).unwrap();
        let mut main = Journal::open_as(&main_path, 1).unwrap();
        let mut copy = Journal::open_as(&copy_path, 0).unwrap();

        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let addr = listener.local_addr().unwrap();
        let handled = std::thread::scope(|scope| {
            let server = scope.spawn(|| serve_forever(&listener, &mut main, Mode::Open, 2));
            {
                // 8 字节大端长度 1 + 非法 UTF-8：反序列化/验签阶段必失败。
                let mut bad = TcpStream::connect(addr).unwrap();
                let mut bytes = 1u64.to_be_bytes().to_vec();
                bytes.push(0xff);
                bad.write_all(&bytes).unwrap();
                let _ = bad.shutdown(std::net::Shutdown::Both);
            }
            let pulled = pull_delta(addr, &mut copy, Mode::Open);
            assert!(pulled.is_ok(), "坏连接把串行服务打挂了：{pulled:?}");
            server.join().unwrap().unwrap()
        });
        assert_eq!(handled, 2, "坏连接和正常连接都应被 accept 计数");
        let _ = std::fs::remove_dir_all(&base);
    }
}
