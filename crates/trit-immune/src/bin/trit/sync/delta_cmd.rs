//! `trit sync delta <addr>`：只拉不推的增量同步（帧 v2 水位）。
//!
//! 与 `pull` 的区别只有一处语义：对端只回**本机缺的尾巴**，且不会把本机条目并进它的账本。
//! 所以 delta 适合「边缘机跟着主库走」，pull 适合「两边对着合并」。
//!
//! 对端如果是不认 v2 的老服务端（`serve_merge_with` 那条老路径），它会回一份全量规范日志——
//! 本机照样合并得对，只是白跑一趟带宽；老到连 v2 帧头都不认的对端会直接断连，那就用 `pull`。

use super::pull::explain;
use super::retry;
use super::{open, parse, CliError};
use std::net::SocketAddr;
use trit_immune::sync::tcp;

pub(super) fn run(args: &[String]) -> Result<(), CliError> {
    let (args, extra) = retry::split(args).map_err(CliError::Usage)?;
    let o = parse(&args)?;
    let addr: SocketAddr = o
        .addr
        .parse()
        .map_err(|_| CliError::Usage(format!("{} 不是 ip:port", o.addr)))?;
    let mut j = open(&o.ledger)?;
    let n = match retry::run(extra, || tcp::pull_delta(addr, &mut j, o.auth.mode())) {
        Ok(n) => n,
        Err(e) if !retry::retryable(&e) => {
            eprintln!("不可重试，拒绝继续：{}", explain(&e));
            std::process::exit(3);
        }
        Err(e) => return Err(CliError::Runtime(format!("增量拉取失败：{}", explain(&e)))),
    };
    println!(
        "从 {addr} 增量拿回 {n} 条（{}；账本 {}）",
        o.auth.describe(),
        o.ledger.display()
    );
    Ok(())
}
