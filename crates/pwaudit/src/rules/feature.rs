//! 候选级特征打分：逐候选给整数分，只影响顺序、不改候选集合；特征是「人怎么挑口令」的粗假设，无训练参数。

use super::Rules;

/// 常见数字尾巴：顺序即常见度，越靠前加分越多。
const TAIL_DIGITS: [&str; 12] = [
    "1", "123", "0", "12", "1234", "00", "7", "666", "888", "007", "321", "000",
];

const WIDTH_MAX: u64 = 8_000_000; // 超了直接拒；静默退回别的顺序会让台账 order 与真实顺序不符

fn is_year_tail(s: &str) -> bool {
    (1950..=2029).contains(&s.parse::<u32>().unwrap_or(0))
}

fn tail_digits(s: &str) -> &str {
    // 末尾连续数字；按字节倒着找，遇非数字字节截断
    let b = s.as_bytes();
    let mut i = b.len();
    while i > 0 && b[i - 1].is_ascii_digit() {
        i -= 1;
    }
    &s[i..]
}

/// 最长连续重复字符长度（"aaa" = 3）。
fn max_run(s: &str) -> usize {
    let (mut best, mut cur, mut prev) = (0, 0, None);
    for c in s.chars() {
        cur = if Some(c) == prev { cur + 1 } else { 1 };
        prev = Some(c);
        best = best.max(cur);
    }
    best
}

/// 候选打分。返回值只有相对意义：越大越该先试。
pub(crate) fn score(s: &str) -> i64 {
    let mut sc = 0i64;
    let len = s.chars().count() as i64;
    let tail = tail_digits(s);
    let tail_len = tail.len() as i64;

    // 长度：8–12 位是泄露库的众数区间，过短过长都降权。
    sc += match len {
        6..=12 => 10,
        13..=16 => 2,
        _ => -6,
    };

    if !tail.is_empty() {
        if is_year_tail(tail) {
            sc += 40;
        }
        if let Some(pos) = TAIL_DIGITS.iter().position(|t| *t == tail) {
            sc += 24 - (pos as i64) * 2;
        }
        sc += match tail_len {
            1 | 2 => 8,
            4 if is_year_tail(tail) => 4,
            4 => -2,
            _ => 0,
        };
        if tail_len >= 5 {
            sc -= 12; // 四位以上又不是年份，多半不是人挑的
        }
    }

    // 大小写形态：首字母大写 + 其余小写是最常见的书写习惯；全大写少见。
    let mut chars = s.chars();
    if let Some(first) = chars.next() {
        if first.is_uppercase() && chars.clone().all(|c| !c.is_uppercase()) {
            sc += 14;
        } else if s.chars().all(|c| !c.is_uppercase()) {
            sc += 6;
        } else if s.chars().all(|c| !c.is_lowercase()) {
            sc -= 18;
        }
    }

    if s.contains('@') || s.contains('0') || s.contains('1') || s.contains('$') {
        sc += 8; // leet 痕迹
    }
    if max_run(s) >= 3 {
        sc -= 10;
    }
    if s.ends_with(|c: char| c.is_ascii_punctuation()) {
        sc += 4; // 尾部符号（只有 wide 会生成）比尾部数字少见
    }
    sc
}

/// 先按 `rank` 铺一遍（保证候选集合与其它顺序一致），按「分数降序、枚举位次升序」排好。
/// 序列只取决于词表与规则、与目标无关，整轮审计算一次就够。
pub(crate) fn order(r: &Rules) -> Vec<(String, &'static str)> {
    let est = r.estimate();
    if est > WIDTH_MAX {
        eprintln!(
            "--order feature 的候选上界是 {WIDTH_MAX}，当前 {est}；调小 digit_max / years 或去掉 --mask"
        );
        std::process::exit(2);
    }
    let mut cands: Vec<(i64, u32, &'static str, String)> = Vec::new();
    let mut idx = 0u32;
    r.for_each_by_rank(&mut |s: &str, kind: &'static str| {
        cands.push((score(s), idx, kind, s.to_string()));
        idx += 1;
        true
    });
    cands.sort_by(|a, b| b.0.cmp(&a.0).then(a.1.cmp(&b.1)));
    cands.into_iter().map(|(_, _, k, s)| (s, k)).collect()
}

pub(crate) fn for_each<F>(r: &Rules, f: &mut F) -> u64
where
    F: FnMut(&str, &'static str) -> bool,
{
    let mut tries = 0u64;
    for (s, kind) in order(r) {
        tries += 1;
        if !f(&s, kind) {
            return tries;
        }
    }
    tries
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::rules::{Order, Preset, RuleSpec};

    #[test]
    fn year_tail_beats_random_four_digits() {
        assert!(score("tiger1987") > score("tiger7341"));
        assert!(score("maple2024") > score("maple9382"));
    }

    #[test]
    fn common_tails_come_first() {
        assert!(score("tiger123") > score("tiger457"));
        assert!(score("tiger1") > score("tiger9"));
    }

    #[test]
    fn shape_and_noise() {
        assert!(score("Tiger1987") > score("TIGER1987"));
        assert!(score("tiger1987") > score("tigerrr1987"));
        assert!(score("tiger198712") < score("tiger1987"));
    }

    #[test]
    fn tail_and_run_helpers() {
        assert_eq!(tail_digits("abc123"), "123");
        assert_eq!(tail_digits("abc"), "");
        assert_eq!(max_run("aabbbc"), 3);
        assert_eq!(max_run("abc"), 1);
    }

    #[test]
    fn feature_order_only_reorders() {
        // J7：只改顺序，候选集合与 class 必须逐条相同。
        let mut sets = Vec::new();
        for order in [Order::Class, Order::Feature] {
            let r = Rules {
                words: vec!["tiger".to_string(), "maple".to_string()],
                spec: RuleSpec::preset(Preset::Basic),
                mask: None,
                order,
            };
            let mut seen = Vec::new();
            r.for_each(|s, _| {
                seen.push(s.to_string());
                true
            });
            seen.sort();
            sets.push(seen);
        }
        assert_eq!(sets[0], sets[1], "feature 的候选集合必须与 class 相同");
    }

    #[test]
    fn likely_candidates_come_first() {
        let r = Rules {
            words: vec![
                "tiger".to_string(),
                "maple".to_string(),
                "coral".to_string(),
            ],
            spec: RuleSpec::preset(Preset::Full),
            mask: None,
            order: Order::Feature,
        };
        let mut seen = Vec::new();
        r.for_each(|s, _| {
            seen.push(s.to_string());
            true
        });
        let pos = |n: &str| seen.iter().position(|s| s == n).unwrap();
        // 这两对在 rank 序下是反的：只有加分真生效才翻得过来。
        assert!(
            pos("tiger123") < pos("tiger120"),
            "常见尾巴要排在普通数字前"
        );
        assert!(
            pos("tiger2024") < pos("tiger1234"),
            "年份要排在非年份四位数字前"
        );
    }
}
