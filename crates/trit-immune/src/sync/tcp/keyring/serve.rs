//! 一次连接怎么处理 + 三种帧认证形态（从 `tcp/keyring.rs` 拆出）。
//!
//! 三种帧认证形态共用同一条处理路径：明文、单 PSK、密钥环。差别只在签名/验签用哪把钥，
//! 帧格式与合并语义完全一致——所以这里用 [`Mode`] 收口，避免三份复制粘贴各走各的。
//! accept 循环（串行 / 有界并发）在 `accept` 子模块，那层不关心认证怎么算。

use super::*;

mod accept;
pub use accept::{serve_forever, serve_parallel};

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

/// 验签 + 合并 + 签回帧。**唯一碰账本的一段**：并发版就在锁里调它。
pub(super) fn merge_frame(
    local: &mut Journal,
    mode: Mode<'_>,
    frame: &str,
) -> io::Result<(MergeOutcome, String)> {
    let remote = mode.verify(frame)?;
    let mine = parse_log_file(local.path())?;
    let w = local.clock().writer();
    let out = merge_replicas(vec![(w, mine), (remote.writer, remote.stamped)]);
    let reply = mode.sign(&encode_frame(w, &out.canonical))?;
    local.adopt(out.canonical.clone())?;
    Ok((out, reply))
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
    let (out, reply) = merge_frame(local, mode, &frame)?;
    write_frame(stream, &reply)?;
    Ok(out)
}
