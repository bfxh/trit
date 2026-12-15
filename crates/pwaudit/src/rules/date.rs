//! 日期块：纯数字生日。三种排版 `DDMMYYYY` / `YYYYMMDD` / `DDMMYY`，
//! 年份固定 1900–2099，按「出生年份热区在前」的层序铺开。

/// 出生年份热区：先铺这一段，再补其余年份。
const HOT: (u32, u32) = (1970, 2009);

const fn days(m: u32, y: u32) -> u32 {
    match m {
        1 | 3 | 5 | 7 | 8 | 10 | 12 => 31,
        4 | 6 | 9 | 11 => 30,
        _ => {
            if (y.is_multiple_of(4) && !y.is_multiple_of(100)) || y.is_multiple_of(400) {
                29
            } else {
                28
            }
        }
    }
}

fn year_days(y: u32) -> u32 {
    (1..=12).map(|m| days(m, y)).sum()
}

/// 候选总数：每年天数 × 3 种排版。
pub(crate) fn count() -> u64 {
    (1900..=2099u32).map(|y| u64::from(year_days(y)) * 3).sum()
}

/// 层序：热区年份（1970–2009）先来，其余按年份升序补完。年内按日历顺序。
fn years() -> impl Iterator<Item = u32> {
    let (a, b) = HOT;
    (a..=b).chain((1900..=2099).filter(move |y| !(a..=b).contains(y)))
}

/// 按规则开关决定是否铺日期块；返回 false 表示枚举被中途叫停。
pub(crate) fn emit<F>(spec: &super::RuleSpec, f: &mut F, tries: &mut u64) -> bool
where
    F: FnMut(&str, &'static str) -> bool,
{
    if !spec.digits.dates || spec.digits.max == 0 {
        return true;
    }
    let n = for_each(f);
    *tries += n;
    n == count()
}

/// 逐个产出日期候选；返回实际尝试次数。
pub(crate) fn for_each<F>(f: &mut F) -> u64
where
    F: FnMut(&str, &'static str) -> bool,
{
    let mut tries = 0u64;
    for y in years() {
        for m in 1..=12u32 {
            for d in 1..=days(m, y) {
                let yy = y % 100;
                for s in [
                    format!("{:02}{:02}{:04}", d, m, y),
                    format!("{:04}{:02}{:02}", y, m, d),
                    format!("{:02}{:02}{:02}", d, m, yy),
                ] {
                    tries += 1;
                    if !f(&s, "rule:date") {
                        return tries;
                    }
                }
            }
        }
    }
    tries
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn count_matches_emission() {
        let mut n = 0u64;
        for_each(&mut |_, _| {
            n += 1;
            true
        });
        assert_eq!(n, count());
    }

    #[test]
    fn every_candidate_is_a_real_date() {
        let mut bad = Vec::new();
        for_each(&mut |s, _| {
            let ok = match s.len() {
                8 => {
                    let ok = |d: u32, m: u32, y: u32| {
                        (1..=31).contains(&d) && (1..=12).contains(&m) && d <= days(m, y)
                    };
                    let n = |a: usize, b: usize| s[a..b].parse::<u32>().unwrap();
                    ok(n(0, 2), n(2, 4), n(4, 8)) || ok(n(6, 8), n(4, 6), n(0, 4))
                }
                6 => {
                    let (d, m) = (&s[0..2], &s[2..4]);
                    (1..=31).contains(&d.parse::<u32>().unwrap())
                        && (1..=12).contains(&m.parse::<u32>().unwrap())
                        && d.parse::<u32>().unwrap() <= days(m.parse().unwrap(), 2000)
                }
                _ => false,
            };
            if !ok {
                bad.push(s.to_string());
            }
            true
        });
        assert!(bad.is_empty(), "非法日期：{:?}", &bad[..bad.len().min(5)]);
    }

    #[test]
    fn hot_years_come_first() {
        let mut first = Vec::new();
        for_each(&mut |s, _| {
            if s.len() == 8 {
                first.push(s[4..8].parse::<u32>().unwrap());
            }
            first.len() < 2
        });
        assert_eq!(first[0], 1970);
    }
}
