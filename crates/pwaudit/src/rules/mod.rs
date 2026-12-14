//! 候选生成：字典 / 变异 / 掩码。全部确定、可枚举、可算总数。
//!
//! 规则来源两处：预设（`--preset dict|basic|full`）与外部规则文件（`--rules <path>`，
//! 行式 `key = value` 格式，见 `RuleSpec::parse` 的文档注释）。

use std::collections::HashSet;
use std::fs;
use std::path::Path;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Variant {
    Dict,
    Lower,
    Upper,
    Cap,
    Rev,
    Dup,
    Leet,
    /// 词 + 单个符号（`!@#$%^&*.-_`）
    Symbol,
    /// 词 + 符号 + 一位数字
    SepDigit,
    /// 词 + 四位补零数字（`0000`..`9999`）
    Pad4,
}

impl Variant {
    pub fn name(self) -> &'static str {
        match self {
            Variant::Dict => "dict",
            Variant::Lower => "dict:lower",
            Variant::Upper => "dict:upper",
            Variant::Cap => "dict:cap",
            Variant::Rev => "dict:rev",
            Variant::Dup => "dict:dup",
            Variant::Leet => "rule:leet",
            Variant::Symbol => "rule:symbol",
            Variant::SepDigit => "rule:sep",
            Variant::Pad4 => "rule:pad4",
        }
    }

    pub fn parse(s: &str) -> Option<Self> {
        match s.trim().to_ascii_lowercase().as_str() {
            "dict" => Some(Variant::Dict),
            "lower" => Some(Variant::Lower),
            "upper" => Some(Variant::Upper),
            "cap" => Some(Variant::Cap),
            "rev" => Some(Variant::Rev),
            "dup" => Some(Variant::Dup),
            "leet" => Some(Variant::Leet),
            "symbol" => Some(Variant::Symbol),
            "sep" => Some(Variant::SepDigit),
            "pad4" => Some(Variant::Pad4),
            _ => None,
        }
    }

    /// 一词只产出一个候选，还是展开成一族候选。
    pub fn is_expansion(self) -> bool {
        matches!(self, Variant::Symbol | Variant::SepDigit | Variant::Pad4)
    }

    /// 展开型变体的候选数（单串型为 1）。
    pub fn width(self) -> u64 {
        match self {
            Variant::Symbol => SYMBOLS.chars().count() as u64,
            Variant::SepDigit => SYMBOLS.chars().count() as u64 * 10,
            Variant::Pad4 => 10_000,
            _ => 1,
        }
    }

    fn render(self, w: &str) -> String {
        match self {
            Variant::Dict => w.to_string(),
            Variant::Lower => w.to_lowercase(),
            Variant::Upper => w.to_uppercase(),
            Variant::Cap => {
                let mut chars = w.chars();
                match chars.next() {
                    Some(c) => {
                        let mut s = c.to_uppercase().to_string();
                        s.push_str(&chars.as_str().to_lowercase());
                        s
                    }
                    None => String::new(),
                }
            }
            Variant::Rev => w.chars().rev().collect(),
            Variant::Dup => format!("{}{}", w, w),
            Variant::Leet => leetify(w),
            Variant::Symbol | Variant::SepDigit | Variant::Pad4 => w.to_string(),
        }
    }
}

const SYMBOLS: &str = "!@#$%^&*.-_";

const ALL_VARIANTS: [Variant; 7] = [
    Variant::Dict,
    Variant::Lower,
    Variant::Upper,
    Variant::Cap,
    Variant::Rev,
    Variant::Dup,
    Variant::Leet,
];

const WIDE_VARIANTS: [Variant; 10] = [
    Variant::Dict,
    Variant::Lower,
    Variant::Upper,
    Variant::Cap,
    Variant::Rev,
    Variant::Dup,
    Variant::Leet,
    Variant::Symbol,
    Variant::SepDigit,
    Variant::Pad4,
];

/// 一条规则的全部参数：开哪些变体、后缀数字上界、年份区间（闭区间）。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RuleSpec {
    pub variants: Vec<Variant>,
    pub digit_max: u32,
    pub years: Option<(u32, u32)>,
}

impl Default for RuleSpec {
    fn default() -> Self {
        RuleSpec {
            variants: ALL_VARIANTS.to_vec(),
            digit_max: 100,
            years: None,
        }
    }
}

impl RuleSpec {
    pub fn preset(p: Preset) -> Self {
        match p {
            Preset::Dict => RuleSpec {
                variants: ALL_VARIANTS.to_vec(),
                digit_max: 0,
                years: None,
            },
            Preset::Basic => RuleSpec {
                variants: ALL_VARIANTS.to_vec(),
                digit_max: 100,
                years: None,
            },
            Preset::Full => RuleSpec {
                variants: ALL_VARIANTS.to_vec(),
                digit_max: 10_000,
                years: Some((1900, 2099)),
            },
            Preset::Wide => RuleSpec {
                variants: WIDE_VARIANTS.to_vec(),
                digit_max: 10_000,
                years: Some((1900, 2099)),
            },
        }
    }

    /// 每个词的候选数（不含掩码）。展开型变体按宽度计。
    pub fn per_word(&self) -> u64 {
        let year_n = match self.years {
            Some((a, b)) => (b - a + 1) as u64,
            None => 0,
        };
        self.variants.iter().map(|v| v.width()).sum::<u64>() + self.digit_max as u64 + year_n
    }

    /// 外部规则文件解析：行式 `key = value`，`#` 起注释，空行忽略；只认三个键
    /// `variants` / `digit_max` / `years`（如 `years = 1900-2099` 或 `years = off`），
    /// 缺的键取默认；未知键、未知变体、重复变体、越界区间一律报错，不静默取默认。
    pub fn parse(text: &str) -> Result<Self, String> {
        let mut spec = RuleSpec {
            variants: Vec::new(),
            digit_max: 100,
            years: None,
        };
        let mut seen_variants = false;
        for (no, raw) in text.lines().enumerate() {
            let line = raw.split('#').next().unwrap_or("").trim();
            if line.is_empty() {
                continue;
            }
            let (k, v) = line
                .split_once('=')
                .ok_or_else(|| format!("第 {} 行缺少 '='：{}", no + 1, raw.trim()))?;
            let key = k.trim().to_ascii_lowercase();
            let val = v.trim();
            match key.as_str() {
                "variants" => {
                    if seen_variants {
                        return Err(format!("第 {} 行：variants 重复定义", no + 1));
                    }
                    seen_variants = true;
                    let mut out = Vec::new();
                    let mut dup = HashSet::new();
                    for part in val.split(',') {
                        let p = part.trim();
                        if p.is_empty() {
                            return Err(format!("第 {} 行：变体列表里有空项", no + 1));
                        }
                        let var = Variant::parse(p)
                            .ok_or_else(|| format!("第 {} 行：未知变体 {}", no + 1, p))?;
                        if !dup.insert(var.name()) {
                            return Err(format!("第 {} 行：变体 {} 重复", no + 1, p));
                        }
                        out.push(var);
                    }
                    if out.is_empty() {
                        return Err(format!("第 {} 行：变体列表为空", no + 1));
                    }
                    spec.variants = out;
                }
                "digit_max" => {
                    let n: u32 = val
                        .parse()
                        .map_err(|_| format!("第 {} 行：digit_max 需要非负整数", no + 1))?;
                    if n > 10_000_000 {
                        return Err(format!("第 {} 行：digit_max {} 超过 1e7 上限", no + 1, n));
                    }
                    spec.digit_max = n;
                }
                "years" => {
                    if val.eq_ignore_ascii_case("off") || val == "0" {
                        spec.years = None;
                    } else {
                        let (a, b) = val
                            .split_once('-')
                            .ok_or_else(|| format!("第 {} 行：years 需要 a-b 或 off", no + 1))?;
                        let a: u32 = a
                            .trim()
                            .parse()
                            .map_err(|_| format!("第 {} 行：years 起点不是整数", no + 1))?;
                        let b: u32 = b
                            .trim()
                            .parse()
                            .map_err(|_| format!("第 {} 行：years 终点不是整数", no + 1))?;
                        if !(1000..=9999).contains(&a) || !(1000..=9999).contains(&b) || a > b {
                            return Err(format!("第 {} 行：years 区间非法 {}", no + 1, val));
                        }
                        spec.years = Some((a, b));
                    }
                }
                other => return Err(format!("第 {} 行：未知键 {}", no + 1, other)),
            }
        }
        if !seen_variants {
            spec.variants = ALL_VARIANTS.to_vec();
        }
        Ok(spec)
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Preset {
    /// 纯字典 + 7 个变体，不追加数字/年份（负结果对照基线）
    Dict,
    /// 字典 + 轻变异（后缀数字 0..100）
    Basic,
    /// 字典 + 重变异（后缀数字 0..10000 + 年份 1900..2099）
    Full,
    /// Full + 三个展开型变体（符号后缀、符号+数字、四位补零数字）
    Wide,
}

impl Preset {
    pub fn parse(s: &str) -> Option<Self> {
        match s.trim().to_ascii_lowercase().as_str() {
            "dict" => Some(Preset::Dict),
            "basic" => Some(Preset::Basic),
            "full" => Some(Preset::Full),
            "wide" => Some(Preset::Wide),
            _ => None,
        }
    }

    pub fn name(self) -> &'static str {
        match self {
            Preset::Dict => "dict",
            Preset::Basic => "basic",
            Preset::Full => "full",
            Preset::Wide => "wide",
        }
    }
}

pub struct Rules {
    pub words: Vec<String>,
    pub spec: RuleSpec,
    pub mask: Option<String>,
    pub order: Order,
}

impl Rules {
    pub fn load(
        path: &Path,
        spec: RuleSpec,
        mask: Option<String>,
        order: Order,
    ) -> std::io::Result<Self> {
        let text = fs::read_to_string(path)?;
        let mut seen = HashSet::new();
        let mut words = Vec::new();
        for line in text.lines() {
            let w = line.trim();
            if w.is_empty() || w.starts_with('#') {
                continue;
            }
            if seen.insert(w.to_string()) {
                words.push(w.to_string());
            }
        }
        Ok(Rules {
            words,
            spec,
            mask,
            order,
        })
    }

    /// 候选总数上界（用于预算规划，不做分配）。与枚举顺序无关。
    pub fn estimate(&self) -> u64 {
        let mut total = (self.words.len() as u64).saturating_mul(self.spec.per_word());
        if let Some(m) = &self.mask {
            total = total.saturating_add(mask_space(m).unwrap_or(0));
        }
        total
    }

    /// 逐条产出候选；`f` 返回 false 即停止。返回实际尝试数。
    pub fn for_each<F>(&self, mut f: F) -> u64
    where
        F: FnMut(&str, &'static str) -> bool,
    {
        match self.order {
            Order::Word => self.for_each_by_word(&mut f),
            Order::Class => self.for_each_by_class(&mut f),
            Order::Rank => self.for_each_by_rank(&mut f),
            // 没带模型时退回固定块序；带模型走 for_each_scored。
            Order::Score => self.for_each_by_rank(&mut f),
            Order::Feature => feature::for_each(self, &mut f),
        }
    }

    fn for_each_by_word<F>(&self, f: &mut F) -> u64
    where
        F: FnMut(&str, &'static str) -> bool,
    {
        let mut tries = 0u64;
        for w in &self.words {
            for var in self.spec.variants.iter().filter(|v| !v.is_expansion()) {
                tries += 1;
                if !f(&var.render(w), var.name()) {
                    return tries;
                }
            }

            for n in 0..self.spec.digit_max {
                tries += 1;
                let s = format!("{}{}", w, n);
                if !f(&s, "rule:digits") {
                    return tries;
                }
            }

            if let Some((a, b)) = self.spec.years {
                for y in a..=b {
                    tries += 1;
                    let s = format!("{}{}", w, y);
                    if !f(&s, "rule:year") {
                        return tries;
                    }
                }
            }

            for var in &self.spec.variants {
                if var.is_expansion() && !emit_expansion(w, *var, f, &mut tries) {
                    return tries;
                }
            }
        }

        if let Some(m) = &self.mask {
            tries += mask_for_each(m, f);
        }
        tries
    }

    /// 按规则类别铺开：数字从小到大、年份从新到旧。候选集合与 `Word` 相同。
    fn for_each_by_class<F>(&self, f: &mut F) -> u64
    where
        F: FnMut(&str, &'static str) -> bool,
    {
        let mut tries = 0u64;
        for var in self.spec.variants.iter().filter(|v| !v.is_expansion()) {
            for w in &self.words {
                tries += 1;
                if !f(&var.render(w), var.name()) {
                    return tries;
                }
            }
        }

        for n in 0..self.spec.digit_max {
            for w in &self.words {
                tries += 1;
                let s = format!("{}{}", w, n);
                if !f(&s, "rule:digits") {
                    return tries;
                }
            }
        }

        if let Some((a, b)) = self.spec.years {
            for y in (a..=b).rev() {
                for w in &self.words {
                    tries += 1;
                    let s = format!("{}{}", w, y);
                    if !f(&s, "rule:year") {
                        return tries;
                    }
                }
            }
        }

        for var in self.spec.variants.iter().filter(|v| v.is_expansion()) {
            for w in &self.words {
                if !emit_expansion(w, *var, f, &mut tries) {
                    return tries;
                }
            }
        }

        if let Some(m) = &self.mask {
            tries += mask_for_each(m, f);
        }
        tries
    }

    /// 按「尾巴常见度」重排：单串变体 → 1/2/3 位数字 → 年份 → 符号类 → 四位数字 → 补零四位 → 掩码。
    /// 只改块的先后，候选多重集合不变，所以 J7 的集合比对仍然成立；不含任何训练参数。
    pub(crate) fn for_each_by_rank<F>(&self, f: &mut F) -> u64
    where
        F: FnMut(&str, &'static str) -> bool,
    {
        let mut tries = 0u64;

        for var in self.spec.variants.iter().filter(|v| !v.is_expansion()) {
            for w in &self.words {
                tries += 1;
                if !f(&var.render(w), var.name()) {
                    return tries;
                }
            }
        }

        // 短数字尾巴：1 位 / 2 位 / 3 位，各占一块，块内跨词。
        for (lo, hi) in [(0u32, 10u32), (10, 100), (100, 1_000)] {
            for n in lo..hi.min(self.spec.digit_max) {
                for w in &self.words {
                    tries += 1;
                    let s = format!("{}{}", w, n);
                    if !f(&s, "rule:digits") {
                        return tries;
                    }
                }
            }
        }

        if let Some((a, b)) = self.spec.years {
            for y in (a..=b).rev() {
                for w in &self.words {
                    tries += 1;
                    let s = format!("{}{}", w, y);
                    if !f(&s, "rule:year") {
                        return tries;
                    }
                }
            }
        }

        // 符号类尾巴（11 + 110 个候选）排在四位数字之前。
        for var in self
            .spec
            .variants
            .iter()
            .filter(|v| matches!(v, Variant::Symbol | Variant::SepDigit))
        {
            for w in &self.words {
                if !emit_expansion(w, *var, f, &mut tries) {
                    return tries;
                }
            }
        }

        for n in 1_000..self.spec.digit_max {
            for w in &self.words {
                tries += 1;
                let s = format!("{}{}", w, n);
                if !f(&s, "rule:digits") {
                    return tries;
                }
            }
        }

        for var in self
            .spec
            .variants
            .iter()
            .filter(|v| matches!(v, Variant::Pad4))
        {
            for w in &self.words {
                if !emit_expansion(w, *var, f, &mut tries) {
                    return tries;
                }
            }
        }

        if let Some(m) = &self.mask {
            tries += mask_for_each(m, f);
        }
        tries
    }

    /// 按 `ScoreModel` 排序：块权重降序（同权重按 `rank` 的块序），块内词按频率降序。
    pub fn for_each_scored<F>(&self, f: &mut F, model: &ScoreModel) -> u64
    where
        F: FnMut(&str, &'static str) -> bool,
    {
        let words = self.words_by_freq(model);
        let mut blocks = blocks();
        blocks.sort_by(|a, b| {
            let wa = model.weight(a.key());
            let wb = model.weight(b.key());
            wb.partial_cmp(&wa)
                .unwrap_or(std::cmp::Ordering::Equal)
                .then(a.rank().cmp(&b.rank()))
        });
        let mut tries = 0u64;
        for block in &blocks {
            if !self.emit_block(block, &words, f, &mut tries) {
                return tries;
            }
        }
        tries
    }

    fn words_by_freq(&self, model: &ScoreModel) -> Vec<&String> {
        let mut ws: Vec<(usize, &String)> = self.words.iter().enumerate().collect();
        ws.sort_by(|a, b| {
            let fa = model.freq.get(a.1.as_str()).copied().unwrap_or(0);
            let fb = model.freq.get(b.1.as_str()).copied().unwrap_or(0);
            fb.cmp(&fa).then(a.0.cmp(&b.0))
        });
        ws.into_iter().map(|(_, w)| w).collect()
    }

    fn emit_block<F>(&self, block: &Block, words: &[&String], f: &mut F, tries: &mut u64) -> bool
    where
        F: FnMut(&str, &'static str) -> bool,
    {
        match block {
            Block::Variant(v) => {
                if !self.spec.variants.contains(v) {
                    return true;
                }
                for w in words {
                    *tries += 1;
                    if !f(&v.render(w), v.name()) {
                        return false;
                    }
                }
            }
            Block::Digits(lo, hi) => {
                for n in *lo..(*hi).min(self.spec.digit_max) {
                    for w in words {
                        *tries += 1;
                        let s = format!("{}{}", w, n);
                        if !f(&s, "rule:digits") {
                            return false;
                        }
                    }
                }
            }
            Block::Year => {
                if let Some((a, b)) = self.spec.years {
                    for y in (a..=b).rev() {
                        for w in words {
                            *tries += 1;
                            let s = format!("{}{}", w, y);
                            if !f(&s, "rule:year") {
                                return false;
                            }
                        }
                    }
                }
            }
            Block::Symbol | Block::Sep | Block::Pad4 => {
                let var = match block {
                    Block::Symbol => Variant::Symbol,
                    Block::Sep => Variant::SepDigit,
                    _ => Variant::Pad4,
                };
                if !self.spec.variants.contains(&var) {
                    return true;
                }
                for w in words {
                    if !emit_expansion(w, var, f, tries) {
                        return false;
                    }
                }
            }
            Block::Mask => {
                if let Some(m) = &self.mask {
                    *tries += mask_for_each(m, f);
                }
            }
        }
        true
    }
}

/// 展开型变体：一个词产出 `width()` 个候选。
fn emit_expansion<F>(w: &str, var: Variant, f: &mut F, tries: &mut u64) -> bool
where
    F: FnMut(&str, &'static str) -> bool,
{
    match var {
        Variant::Symbol => {
            for c in SYMBOLS.chars() {
                *tries += 1;
                if !f(&format!("{}{}", w, c), var.name()) {
                    return false;
                }
            }
        }
        Variant::SepDigit => {
            for c in SYMBOLS.chars() {
                for d in 0..10u32 {
                    *tries += 1;
                    if !f(&format!("{}{}{}", w, c, d), var.name()) {
                        return false;
                    }
                }
            }
        }
        Variant::Pad4 => {
            for n in 0..10_000u32 {
                *tries += 1;
                if !f(&format!("{}{:04}", w, n), var.name()) {
                    return false;
                }
            }
        }
        _ => {}
    }
    true
}

fn leetify(w: &str) -> String {
    let mut s = String::with_capacity(w.len());
    for c in w.chars() {
        s.push(match c {
            'a' | 'A' => '@',
            'e' | 'E' => '3',
            'i' | 'I' => '1',
            'o' | 'O' => '0',
            's' | 'S' => '$',
            _ => c,
        });
    }
    s
}

mod feature;
mod mask;
mod order;
mod score;
use mask::mask_for_each;
pub use mask::mask_space;
pub use order::Order;
pub use score::ScoreModel;

/// 候选级排序的全量序列：只取决于词表与规则，整轮审计算一次、所有目标共用。
pub fn feature_order(r: &Rules) -> Vec<(String, &'static str)> {
    feature::order(r)
}
use score::{Block, blocks};

#[cfg(test)]
mod tests;

#[cfg(test)]
mod tests_score;
