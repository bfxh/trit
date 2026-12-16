//! 日志帧格式：v1 全量、v2 带水位（增量）。从 `sync.rs` 拆出（那一支已顶到行数上限）。
//!
//! v1（老格式，永远读得懂）：
//!
//! ```text
//! trit-immune-log v1
//! WRITER\t<本副本写者 id>
//! <物理>:<计数>:<写者>\t<OP>...
//! ...
//! ```
//!
//! v2 在 `WRITER` 行后多一段 `HAVE`（可 0..n 行），表示**发送方手里每个写者有多少条**
//! （`HAVE\t<写者>:<条数>`），日志行可省——只报水位不带动条目就是「探针」。
//!
//! 为什么水位用「条数」而不是 HLC：HLC 的 `counter` 在同一毫秒内递增、换毫秒后归零，
//! 不是随写者单调的量，拿它当水位会漏条目。而**每个写者的条目在任一副本日志里都是一个
//! 前缀**（日志总是整份传输、合并取并集、追加只往尾上加），所以「该写者前 n 条」在任何
//! 副本里都是同一批——条数才是可用的水位。
//!
//! 这个前缀性质是增量同步的地基，不是装饰：谁要引入「截断/重写日志」就得同时废掉这里。

use crate::delta::{self, Stamped};
use crate::journal;
use std::collections::HashMap;

/// 全量帧头（v1，不动）。
pub const LOG_FRAME_HEADER: &str = "trit-immune-log v1";
/// 带水位的帧头（v2）。
pub const LOG_FRAME_HEADER_V2: &str = "trit-immune-log v2";

/// 日志传输帧。
#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct LogFrame {
    /// 发送副本自己的写者 id（其日志里自有增量的命名空间）。
    pub writer: u32,
    /// 发送方各写者的水位（`写者 -> 条数`）。v1 帧为空 ⇒ 不是增量探针。
    pub have: Vec<(u32, usize)>,
    pub stamped: Vec<Stamped>,
}

/// 把本副本日志编码成全量帧（v1，与老对端互通）。
pub fn encode_frame(writer: u32, stream: &[Stamped]) -> String {
    let mut out = String::new();
    out.push_str(LOG_FRAME_HEADER);
    out.push('\n');
    out.push_str(&format!("WRITER\t{writer}\n"));
    for s in stream {
        out.push_str(&format!("{}\t{}\n", s.ts, delta::encode(&s.delta)));
    }
    out
}

/// 编码带水位的帧（v2）：`have` 取自 `mine`，`send` 是要带的条目（探针就传空）。
pub fn encode_delta(writer: u32, mine: &[Stamped], send: &[Stamped]) -> String {
    let mut out = String::new();
    out.push_str(LOG_FRAME_HEADER_V2);
    out.push('\n');
    out.push_str(&format!("WRITER\t{writer}\n"));
    for (w, n) in count_by_writer(mine) {
        out.push_str(&format!("HAVE\t{w}:{n}\n"));
    }
    for s in send {
        out.push_str(&format!("{}\t{}\n", s.ts, delta::encode(&s.delta)));
    }
    out
}

/// 统计一份日志里每个写者各有多少条（按写者升序，保证帧文本稳定）。
pub fn count_by_writer(stream: &[Stamped]) -> Vec<(u32, usize)> {
    let mut m: HashMap<u32, usize> = HashMap::new();
    for s in stream {
        *m.entry(s.ts.writer).or_insert(0) += 1;
    }
    let mut v: Vec<(u32, usize)> = m.into_iter().collect();
    v.sort_unstable();
    v
}

/// 选出对端缺的条目：每个写者跳过对端已经有的前 n 条。
///
/// 依赖 `frame.rs` 顶部写的「每写者前缀」性质；对端没提过的写者水位按 0 算（全发）。
pub fn select_missing(mine: &[Stamped], have: &[(u32, usize)]) -> Vec<Stamped> {
    let mut seen: HashMap<u32, usize> = HashMap::new();
    let mut out = Vec::new();
    for s in mine {
        let n = seen.entry(s.ts.writer).or_insert(0);
        *n += 1;
        let known = have
            .iter()
            .find(|(w, _)| *w == s.ts.writer)
            .map_or(0, |(_, k)| *k);
        if *n > known {
            out.push(s.clone());
        }
    }
    out
}

/// 解析传输帧（v1 / v2 都认）。
pub fn parse_frame(text: &str) -> Result<LogFrame, String> {
    let mut lines = text.lines();
    let v2 = match lines.next() {
        Some(h) if h.trim_end_matches('\r') == LOG_FRAME_HEADER => false,
        Some(h) if h.trim_end_matches('\r') == LOG_FRAME_HEADER_V2 => true,
        Some(other) => return Err(format!("日志帧头部不合法：{other:?}")),
        None => return Err("空帧".into()),
    };
    let writer_line = lines.next().ok_or("缺少 WRITER 行")?;
    let mut wf = writer_line.split('\t');
    let bad = || "WRITER 行不合法".to_string();
    if wf.next() != Some("WRITER") {
        return Err(bad());
    }
    let writer = wf
        .next()
        .ok_or_else(bad)?
        .parse::<u32>()
        .map_err(|_| bad())?;
    if wf.next().is_some() {
        return Err(bad());
    }
    let mut have = Vec::new();
    let mut stamped = Vec::new();
    for line in lines {
        if line.trim().is_empty() {
            continue;
        }
        if v2 {
            if let Some(rest) = line.strip_prefix("HAVE\t") {
                if !stamped.is_empty() {
                    return Err("HAVE 段必须紧跟在 WRITER 行后".into());
                }
                let (w, n) = rest.split_once(':').ok_or("HAVE 行不合法")?;
                let w = w.parse::<u32>().map_err(|_| "HAVE 行写者不合法")?;
                let n = n.parse::<usize>().map_err(|_| "HAVE 行条数不合法")?;
                have.push((w, n));
                continue;
            }
        }
        let (ts, d) = journal::parse_stamped_line(line)?;
        stamped.push(Stamped { ts, delta: d });
    }
    Ok(LogFrame {
        writer,
        have,
        stamped,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::hlc::Hlc;

    fn s(writer: u32, counter: u32) -> Stamped {
        Stamped {
            ts: Hlc {
                physical_ms: 1_000 + counter as u64,
                counter,
                writer,
            },
            delta: delta::Delta::Root {
                title: format!("r{writer}-{counter}"),
            },
        }
    }

    #[test]
    fn v1_frame_roundtrip_has_no_watermark() {
        let log = vec![s(0, 0), s(0, 1)];
        let f = parse_frame(&encode_frame(0, &log)).unwrap();
        assert_eq!(f.writer, 0);
        assert!(f.have.is_empty(), "v1 不是探针");
        assert_eq!(f.stamped, log);
    }

    #[test]
    fn v2_frame_carries_watermarks_and_entries() {
        let log = vec![s(0, 0), s(0, 1), s(1, 0)];
        let text = encode_delta(0, &log, &log[1..]);
        let f = parse_frame(&text).unwrap();
        assert_eq!(f.have, vec![(0, 2), (1, 1)], "水位=每写者条数");
        assert_eq!(f.stamped, log[1..].to_vec());
    }

    #[test]
    fn probe_carries_no_entries() {
        let log = vec![s(0, 0)];
        let f = parse_frame(&encode_delta(0, &log, &[])).unwrap();
        assert!(f.stamped.is_empty());
        assert_eq!(f.have, vec![(0, 1)]);
    }

    #[test]
    fn select_missing_sends_only_the_tail_of_each_writer() {
        let mine = vec![s(0, 0), s(0, 1), s(0, 2), s(1, 0), s(1, 1)];
        // 对端有 0 号写者的前 1 条、1 号写者的前 2 条
        let miss = select_missing(&mine, &[(0, 1), (1, 2)]);
        assert_eq!(miss, vec![s(0, 1), s(0, 2)], "只补尾巴");
    }

    #[test]
    fn unknown_writer_is_sent_whole() {
        let mine = vec![s(0, 0), s(1, 0), s(1, 1)];
        let miss = select_missing(&mine, &[(0, 1)]);
        assert_eq!(miss, vec![s(1, 0), s(1, 1)], "对端没提过的写者要全给");
    }

    #[test]
    fn ahead_watermark_sends_nothing() {
        let mine = vec![s(0, 0)];
        assert!(select_missing(&mine, &[(0, 9)]).is_empty(), "对端比我还全");
    }

    #[test]
    fn have_after_entries_is_rejected() {
        let log = vec![s(0, 0)];
        let mut text = encode_delta(0, &log, &log);
        text.push_str("HAVE\t0:2\n");
        assert!(parse_frame(&text).is_err(), "HAVE 段乱序要拒");
    }
}
