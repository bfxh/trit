//! 打分排序模型：块权重、词频与块定义。

use std::collections::HashMap;

use super::*;
/// 打分排序支持的块键。缺省的键按 0 处理（同权重退回 `rank` 的块序）。
pub const SCORE_KEYS: [&str; 17] = [
    "v:dict", "v:lower", "v:upper", "v:cap", "v:rev", "v:dup", "v:leet", "d1", "d2", "d3", "year",
    "symbol", "sep", "d4", "pad4", "mask", "date",
];

#[derive(Clone, Copy)]
pub(crate) enum Block {
    Variant(Variant),
    Digits(u32, u32),
    Year,
    Date,
    Symbol,
    Sep,
    Pad4,
    Mask,
}

pub(crate) fn blocks() -> Vec<Block> {
    let mut out = Vec::with_capacity(16);
    for v in ALL_VARIANTS {
        out.push(Block::Variant(v));
    }
    out.push(Block::Digits(0, 10));
    out.push(Block::Digits(10, 100));
    out.push(Block::Digits(100, 1_000));
    out.push(Block::Year);
    out.push(Block::Date);
    out.push(Block::Symbol);
    out.push(Block::Sep);
    out.push(Block::Digits(1_000, 10_000));
    out.push(Block::Pad4);
    out.push(Block::Mask);
    out
}
impl Block {
    pub(crate) fn key(self) -> &'static str {
        match self {
            Block::Variant(v) => match v {
                Variant::Dict => "v:dict",
                Variant::Lower => "v:lower",
                Variant::Upper => "v:upper",
                Variant::Cap => "v:cap",
                Variant::Rev => "v:rev",
                Variant::Dup => "v:dup",
                Variant::Leet => "v:leet",
                _ => "v:dict",
            },
            Block::Digits(0, 10) => "d1",
            Block::Digits(10, 100) => "d2",
            Block::Digits(100, 1_000) => "d3",
            Block::Digits(_, _) => "d4",
            Block::Year => "year",
            Block::Date => "date",
            Block::Symbol => "symbol",
            Block::Sep => "sep",
            Block::Pad4 => "pad4",
            Block::Mask => "mask",
        }
    }

    pub(crate) fn rank(self) -> u32 {
        match self {
            Block::Variant(v) => match v {
                Variant::Dict => 0,
                Variant::Lower => 1,
                Variant::Upper => 2,
                Variant::Cap => 3,
                Variant::Rev => 4,
                Variant::Dup => 5,
                Variant::Leet => 6,
                _ => 0,
            },
            Block::Digits(0, 10) => 10,
            Block::Digits(10, 100) => 11,
            Block::Digits(100, 1_000) => 12,
            Block::Year | Block::Date => 13,
            Block::Symbol => 14,
            Block::Sep => 15,
            Block::Digits(_, _) => 16,
            Block::Pad4 => 17,
            Block::Mask => 18,
        }
    }
}
/// 块权重 + 词频。两者都只影响顺序，不改变候选集合。
#[derive(Clone, Debug, Default)]
pub struct ScoreModel {
    pub weights: HashMap<String, f64>,
    pub freq: HashMap<String, u64>,
}

impl ScoreModel {
    pub fn weight(&self, key: &str) -> f64 {
        self.weights.get(key).copied().unwrap_or(0.0)
    }

    /// 权重文件：行式 `块键 = 非负浮点`，`#` 起注释。未知键报错，不静默忽略。
    pub fn parse_weights(text: &str) -> Result<HashMap<String, f64>, String> {
        let mut out = HashMap::new();
        for (no, raw) in text.lines().enumerate() {
            let line = raw.split('#').next().unwrap_or("").trim();
            if line.is_empty() {
                continue;
            }
            let (k, v) = line
                .split_once('=')
                .ok_or_else(|| format!("第 {} 行缺少 '='：{}", no + 1, line))?;
            let key = k.trim();
            if !SCORE_KEYS.contains(&key) {
                return Err(format!("第 {} 行：未知块键 {}", no + 1, key));
            }
            let w: f64 = v
                .trim()
                .parse()
                .map_err(|_| format!("第 {} 行：权重不是数字", no + 1))?;
            if !w.is_finite() || w < 0.0 {
                return Err(format!("第 {} 行：权重必须是非负有限数", no + 1));
            }
            out.insert(key.to_string(), w);
        }
        Ok(out)
    }

    /// 词频文件：一行 `词 频次`（空白分隔），`#` 起注释；重复取最大。
    pub fn parse_freq(text: &str) -> HashMap<String, u64> {
        let mut out: HashMap<String, u64> = HashMap::new();
        for raw in text.lines() {
            let line = raw.split('#').next().unwrap_or("").trim();
            if line.is_empty() {
                continue;
            }
            let mut parts = line.rsplitn(2, char::is_whitespace);
            let n: u64 = match parts.next().and_then(|s| s.trim().parse().ok()) {
                Some(n) => n,
                None => continue,
            };
            let word = match parts.next() {
                Some(w) => w.trim(),
                None => continue,
            };
            if word.is_empty() {
                continue;
            }
            let e = out.entry(word.to_string()).or_insert(0);
            if n > *e {
                *e = n;
            }
        }
        out
    }
}
