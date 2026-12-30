//! `trit sync pull`：拉一次、合并、按错误种类决定要不要重试。
//!
//! 从 `sync.rs` 拆出来只为行数上限；语义仍在那一支的文档里说明（凭据三种、`--retry` 见
//! [`super::retry`]）。这里只做三件事：剥参数 → 跑一次（带重试）→ 把错误翻成人话。

use super::retry;
use super::{open, parse, CliError};
use std::net::SocketAddr;
use trit_immune::sync::tcp::{self, Mode};
use trit_immune::Journal;

pub(super) fn run(args: &[String]) -> Result<(), CliError> {
    let (args, extra) = retry::split(args).map_err(CliError::Usage)?;
    let o = parse(&args)?;
    let addr: SocketAddr = o
        .addr
        .parse()
        .map_err(|_| CliError::Usage(format!("{} 不是 ip:port", o.addr)))?;
    let mut j = open(&o.ledger)?;
    let once = |j: &mut Journal| match o.auth.mode() {
        Mode::Open => tcp::pull_merge(addr, j),
        Mode::Psk(k) => tcp::pull_merge_with(addr, j, Some(k)),
        Mode::Ring(r) => tcp::pull_merge_ring(addr, j, Some(r)),
    };
    let n = match retry::run(extra, || once(&mut j)) {
        Ok(n) => n,
        // 验签/协议错误重试无意义：退出码 3，让外层脚本别再套循环等一个永远不会好的结果。
        Err(e) if !retry::retryable(&e) => {
            eprintln!("不可重试，拒绝继续：{}", explain(&e));
            std::process::exit(3);
        }
        Err(e) => return Err(CliError::Runtime(format!("拉取失败：{}", explain(&e)))),
    };
    println!(
        "从 {addr} 合并 {n} 条（{}；账本 {}）",
        o.auth.describe(),
        o.ledger.display()
    );
    Ok(())
}

/// 对端验签失败会直接断连、不回错误帧，客户端看到的只有 EOF——翻成人话再报。
pub(super) fn explain(e: &std::io::Error) -> String {
    if e.kind() == std::io::ErrorKind::UnexpectedEof {
        "对端没回帧（多半是验签失败被拒，或对端不是本协议）".to_string()
    } else {
        e.to_string()
    }
}
