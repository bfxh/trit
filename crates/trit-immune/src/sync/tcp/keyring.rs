//! 密钥环（KeyRing）版 TCP 传输（从 `sync/tcp.rs` 拆出，那支已顶到行数预算）：
//! 帧里多一行 `KEYID`，轮换期能验退役钥签的帧。

use super::*;

mod serve;
pub use serve::{serve_forever, serve_parallel, Mode};

/// 客户端（密钥环：签名带 `KEYID`，轮换期能验退役钥的帧）。
///
/// 与 [`pull_merge_with`] 的区别只在线上格式：环签出来的帧多一行 `KEYID`，
/// **老版本对端会拒收**。所以两端都得先升到本版；升级顺序是先服务端（能收旧帧）
/// 再客户端（开始带 id）。
pub fn pull_merge_ring(
    addr: SocketAddr,
    local: &mut Journal,
    ring: Option<&keys::KeyRing>,
) -> io::Result<usize> {
    let mine = parse_log_file(local.path())?;
    let w = local.clock().writer();
    let mut stream = TcpStream::connect(addr)?;
    let frame = encode_frame(w, &mine);
    let frame = match ring {
        Some(r) => r
            .sign_frame(&frame)
            .map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e))?,
        None => frame,
    };
    write_frame(&mut stream, &frame)?;
    let resp = read_frame(&mut stream)?;
    let canonical = match ring {
        Some(r) => r.verify_frame(&resp),
        None => parse_frame(&resp),
    }
    .map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e))?;
    let n = canonical.stamped.len();
    local.adopt(canonical.stamped)?;
    Ok(n)
}

/// 服务端（密钥环：按 `KEYID` 选钥，无 id 的老帧按主钥→退役钥顺序试）。
pub fn serve_merge_ring(
    listener: TcpListener,
    local: &mut Journal,
    ring: Option<&keys::KeyRing>,
) -> io::Result<MergeOutcome> {
    let (mut stream, _) = listener.accept()?;
    let mode = match ring {
        Some(r) => Mode::Ring(r),
        None => Mode::Open,
    };
    serve::handle_stream(&mut stream, local, mode)
}
