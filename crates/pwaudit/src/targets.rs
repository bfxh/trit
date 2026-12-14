//! 清单解析：一行文本 → `Target`（id / algo 原文 / 方案 / 估计耗时）。

use crate::kdf::Scheme;

pub struct Target {
    pub id: String,
    pub algo_raw: String,
    /// 解析好的方案：判定只走它，不再回头读 algo/hash 原始串。Err 就是台账里的 reason。
    pub scheme: Result<Scheme, &'static str>,
    /// 单候选估计耗时（毫秒），只用于 ETA 与闸门，不参与判定。
    pub est_ms: f64,
}

fn json_field(line: &str, key: &str) -> Option<String> {
    let pat = format!("\"{}\"", key);
    let pos = line.find(&pat)? + pat.len();
    let rest = &line[pos..];
    let colon = rest.find(':')? + 1;
    let rest = &rest[colon..];
    let mut chars = rest.chars().skip_while(|c| c.is_whitespace());
    if chars.next()? != '"' {
        return None;
    }
    let mut out = String::new();
    while let Some(c) = chars.next() {
        match c {
            '"' => return Some(out),
            '\\' => {
                let e = chars.next()?;
                out.push(match e {
                    'n' => '\n',
                    't' => '\t',
                    '"' => '"',
                    '\\' => '\\',
                    other => other,
                });
            }
            _ => out.push(c),
        }
    }
    None
}

pub fn json_escape(s: &str) -> String {
    let mut out = String::with_capacity(s.len());
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out
}

/// 把清单一行解成 (id, algo 原文, 方案)。`hash` 列必须是 PHC 串或十六进制摘要。
pub fn parse_target(line: &str) -> (String, String, Result<Scheme, &'static str>) {
    let (id, algo, hash) = if line.starts_with('{') {
        let id = json_field(line, "id").unwrap_or_default();
        let algo = match json_field(line, "algo") {
            Some(a) => a,
            None => return (id, "(bad-input)".to_string(), Err("missing_algo")),
        };
        let hash = match json_field(line, "hash") {
            Some(h) => h,
            None => return (id, algo, Err("missing_hash")),
        };
        (id, algo, hash)
    } else {
        let parts: Vec<&str> = line.split('\t').collect();
        if parts.len() < 3 {
            return (
                parts.first().copied().unwrap_or("(bad-input)").to_string(),
                "(bad-input)".to_string(),
                Err("tsv_needs_id_algo_hash"),
            );
        }
        (
            parts[0].to_string(),
            parts[1].to_string(),
            parts[2].to_string(),
        )
    };
    let scheme = Scheme::parse(&algo, &hash);
    (id, algo, scheme)
}
