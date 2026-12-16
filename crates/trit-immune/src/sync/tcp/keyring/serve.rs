//! 一次连接怎么处理 + 三种帧认证形态（从 `tcp/keyring.rs` 拆出）。
//! 三种形态共用一条路径（明文 / 单 PSK / 密钥环），差别只在签名用哪把钥；帧格式与合并语义一致，
//! 所以用 [`Mode`] 收口。accept 循环在 `accept` 子模块，那层不关心认证怎么算。

use super::*;

mod accept;
mod mode;
pub use accept::{serve_forever, serve_parallel};
pub use mode::Mode;

/// 验签 + 合并 + 签回帧。**唯一碰账本的一段**：并发版就在锁里调它。
///
/// 请求是 v1（无 `HAVE`）⇒ 老语义：双向合并、回全量规范日志。
/// 请求是 v2（带 `HAVE`）⇒ 增量语义：**只把对端缺的尾巴发回去，本机不动**（pull 不再顺手推），
/// 返回的 `canonical` 是「本次发给对端的条目」而不是合并结果。
pub(super) fn merge_frame(
    local: &mut Journal,
    mode: Mode<'_>,
    frame: &str,
) -> io::Result<(MergeOutcome, String)> {
    let remote = mode.verify(frame)?;
    let mine = parse_log_file(local.path())?;
    let w = local.clock().writer();
    if !remote.have.is_empty() {
        let miss = select_missing(&mine, &remote.have);
        let reply = mode.sign(&encode_delta(w, &mine, &miss))?;
        return Ok((
            MergeOutcome {
                canonical: miss,
                ..Default::default()
            },
            reply,
        ));
    }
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
    timeout::harden(stream)?;
    let frame = read_frame(stream)?;
    let (out, reply) = merge_frame(local, mode, &frame)?;
    write_frame(stream, &reply)?;
    Ok(out)
}
