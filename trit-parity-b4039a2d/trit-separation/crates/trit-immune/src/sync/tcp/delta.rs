//! 增量拉取：客户端只报水位、服务端只回尾巴，一次往返就把差集补齐。
//!
//! 为什么值得多一条路径：全量帧是「把我的整份日志发过去、再把规范日志整份收回来」，
//! 每条带宽都是 O(整份日志)，而且一到 64 MiB 帧上限就**彻底同步不了**。增量把每次
//! 交换的体量压到「自上次同步以来的增长」，也顺手把上限从「账本总大小」变成「单次增量」。
//!
//! 语义差别（写清楚，别踩）：增量拉取是**只拉不推**——服务端只读账本、回差集，不会把
//! 客户端的条目并进自己的账本。要推就在对端跑一次 `pull`，或者用全量模式（老行为）。

use super::*;
use crate::sync::frame::{count_by_writer, encode_delta};

/// 增量拉取：发探针（只带水位）→ 收差集 → 本地合并采纳。返回本次采纳的远端条目数。
pub fn pull_delta(addr: SocketAddr, local: &mut Journal, mode: Mode<'_>) -> io::Result<usize> {
    let mine = parse_log_file(local.path())?;
    let w = local.clock().writer();
    let probe = mode.sign(&encode_delta(w, &mine, &[]))?;
    let mut stream = timeout::connect(addr)?;
    write_frame(&mut stream, &probe)?;
    let resp = read_frame(&mut stream)?;
    let remote = mode.verify(&resp)?;
    // 服务端可能比我们落后（比如它刚重置过），差集按两边并集算，绝不能把本机条目丢掉。
    let got = remote.stamped.len();
    // 本地 id 是「日志里第几个 Spawn」，尾巴的第一个 Spawn 在本机日志里是第 base+1 个——
    // 不告诉合并器这个偏移，尾巴里 RECORD 引用的 id 会指到错节点。
    let base = mine
        .iter()
        .filter(|s| matches!(s.delta, crate::delta::Delta::Spawn { .. }))
        .count() as u32;
    let out = merge_with_bases(vec![(w, mine, 0), (remote.writer, remote.stamped, base)]);
    local.adopt(out.canonical)?;
    Ok(got)
}

/// 探针里带的水位（给测试与排查用）：`写者 -> 条数`。
pub fn watermarks(local: &Journal) -> io::Result<Vec<(u32, usize)>> {
    Ok(count_by_writer(&parse_log_file(local.path())?))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::dag::{NodeId, NodeKind};
    use crate::hlc::Hlc;
    use crate::journal::Journal;
    use crate::trit::Trit;

    fn temp(name: &str) -> std::path::PathBuf {
        let p =
            std::env::temp_dir().join(format!("trit-delta-{name}-{}.journal", std::process::id()));
        let _ = std::fs::remove_file(&p);
        p
    }

    #[test]
    fn watermarks_count_per_writer() {
        let p = temp("wm");
        let mut j = Journal::create_as(&p, "main", 0).unwrap();
        let a = j.spawn(NodeId(0), NodeKind::Delta, "a").unwrap();
        j.record(a, Trit::Hardened, None, "ok").unwrap();
        let wm = watermarks(&j).unwrap();
        assert_eq!(wm, vec![(0, 3)], "ROOT + spawn + record");
        let _ = std::fs::remove_file(&p);
        // 保持 Hlc 引用，避免未使用告警影响别的测试文件
        let _ = Hlc::ZERO;
    }
}
