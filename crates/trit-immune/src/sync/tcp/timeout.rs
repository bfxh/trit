//! 同步链路的网络超时：对端半开（连上却不发/不回）不能把调用方永久卡住（M1）。
//!
//! 客户端这支以前没设限时：服务端验签失败会直接断连、不回帧，正常情况能立刻看到 EOF，
//! 但只要对端接住连接就不吭声，`read_frame` 会一直等下去。所以连接建立与超时合并到一处，
//! 客户端与服务端共用同一条口径。

use super::*;
use std::time::Duration;

/// 单次同步的读/写限时（秒）。
const IO_TIMEOUT_SECS: u64 = 30;

/// 连上就把读/写限时设好：客户端只走这一条入口。
pub fn connect(addr: SocketAddr) -> io::Result<TcpStream> {
    let stream = TcpStream::connect(addr)?;
    harden(&stream)?;
    Ok(stream)
}

/// 给已有连接设读/写限时（serve 侧 accept 之后调）。
pub fn harden(stream: &TcpStream) -> io::Result<()> {
    let t = Some(Duration::from_secs(IO_TIMEOUT_SECS));
    stream.set_read_timeout(t)?;
    stream.set_write_timeout(t)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn connect_sets_both_timeouts() {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let addr = listener.local_addr().unwrap();
        // 接住但不说话：连接建立本身成功，限时由 connect 负责设上。
        let soak = std::thread::spawn(move || {
            let (held, _) = listener.accept().unwrap();
            std::thread::sleep(Duration::from_millis(200));
            drop(held);
        });
        let stream = connect(addr).expect("连得上");
        let want = Some(Duration::from_secs(IO_TIMEOUT_SECS));
        assert_eq!(stream.read_timeout().unwrap(), want, "读限时必须设上");
        assert_eq!(stream.write_timeout().unwrap(), want, "写限时必须设上");
        soak.join().unwrap();
    }

    #[test]
    fn silent_peer_fails_instead_of_hanging() {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let addr = listener.local_addr().unwrap();
        let soak = std::thread::spawn(move || {
            let (held, _) = listener.accept().unwrap();
            std::thread::sleep(Duration::from_millis(400));
            drop(held);
        });
        let mut stream = connect(addr).expect("连得上");
        // 把限时压到 50ms：真挂住的话这条测试会 timeout，而不是安静地等 30s。
        stream
            .set_read_timeout(Some(Duration::from_millis(50)))
            .unwrap();
        let err = read_frame(&mut stream).expect_err("对端不说话，读帧必须报错而不是永久等");
        assert!(
            matches!(
                err.kind(),
                io::ErrorKind::WouldBlock | io::ErrorKind::TimedOut
            ),
            "应超时，实得 {:?}",
            err.kind()
        );
        soak.join().unwrap();
    }
}
