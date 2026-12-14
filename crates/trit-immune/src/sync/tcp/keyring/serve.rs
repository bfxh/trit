//! 一次连接怎么处理 + 常驻 accept 循环（从 `tcp/keyring.rs` 拆出）。
//!
//! 三种帧认证形态共用同一条处理路径：明文、单 PSK、密钥环。差别只在签名/验签用哪把钥，
//! 帧格式与合并语义完全一致——所以这里用 [`Mode`] 收口，避免三份复制粘贴各走各的。

use super::*;

/// 帧认证形态。`Open` 是不认证（只用于内网/本地回环）。
#[derive(Clone, Copy)]
pub enum Mode<'a> {
    /// 明文帧，不做认证。
    Open,
    /// 单 PSK 帧认证（[`crate::auth`]）。
    Psk(&'a [u8]),
    /// 密钥环：帧里带 `KEYID`，轮换期能验退役钥签的帧。
    Ring(&'a keys::KeyRing),
}

impl Mode<'_> {
    fn sign(&self, frame: &str) -> io::Result<String> {
        match self {
            Mode::Open => Ok(frame.to_string()),
            Mode::Psk(k) => {
                sign_frame(frame, k).map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e))
            }
            Mode::Ring(r) => r
                .sign_frame(frame)
                .map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e)),
        }
    }

    fn verify(&self, frame: &str) -> io::Result<LogFrame> {
        match self {
            Mode::Open => parse_frame(frame),
            Mode::Psk(k) => verify_frame(frame, k),
            Mode::Ring(r) => r.verify_frame(frame),
        }
        .map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e))
    }
}

/// 处理一条已经 accept 的连接：读帧 → 合并 → 回帧。
pub fn handle_stream(
    stream: &mut TcpStream,
    local: &mut Journal,
    mode: Mode<'_>,
) -> io::Result<MergeOutcome> {
    // 单次 merge 的读/写限时：对端半开不能把这次合并永久卡住（M1）。
    stream.set_read_timeout(Some(std::time::Duration::from_secs(30)))?;
    stream.set_write_timeout(Some(std::time::Duration::from_secs(30)))?;
    let frame = read_frame(stream)?;
    let remote = mode.verify(&frame)?;
    let mine = parse_log_file(local.path())?;
    let w = local.clock().writer();
    let out = merge_replicas(vec![(w, mine), (remote.writer, remote.stamped)]);
    let reply = mode.sign(&encode_frame(w, &out.canonical))?;
    write_frame(stream, &reply)?;
    local.adopt(out.canonical.clone())?;
    Ok(out)
}

/// 串行接连接：`max == 0` 表示一直转到进程被中断，返回实际处理了多少个连接。
///
/// 为什么串行而不是并发：账本是单写者（Journal 的时钟在 `&mut self` 上），并发接会让
/// 两个连接抢同一个时钟；同步是低频运维动作，串行足够，且合并语义更容易讲清楚。
pub fn serve_forever(
    listener: &TcpListener,
    local: &mut Journal,
    mode: Mode<'_>,
    max: usize,
) -> io::Result<usize> {
    let mut done = 0usize;
    while max == 0 || done < max {
        let (mut stream, peer) = listener.accept()?;
        let outcome = handle_stream(&mut stream, local, mode)?;
        done += 1;
        println!("  ← {peer} 合并后 {} 条", outcome.canonical.len());
    }
    Ok(done)
}
