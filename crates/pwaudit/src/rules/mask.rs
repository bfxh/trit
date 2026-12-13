//! 掩码：槽位解析、空间上界与逐条枚举。

pub enum Slot {
    One(char),
    Set(Vec<char>),
}

pub fn mask_slots(pattern: &str) -> Option<Vec<Slot>> {
    let mut slots = Vec::new();
    let mut it = pattern.chars();
    while let Some(c) = it.next() {
        if c == '?' {
            let t = it.next()?;
            let set: Vec<char> = match t {
                'l' => ('a'..='z').collect(),
                'u' => ('A'..='Z').collect(),
                'd' => ('0'..='9').collect(),
                's' => "!@#$%^&*()-_=+[]{};:,.?/".chars().collect(),
                _ => return None,
            };
            slots.push(Slot::Set(set));
        } else {
            slots.push(Slot::One(c));
        }
    }
    if slots.is_empty() {
        return None;
    }
    Some(slots)
}

/// 掩码空间大小；非法模式返回 None。
pub fn mask_space(pattern: &str) -> Option<u64> {
    let slots = mask_slots(pattern)?;
    let mut n = 1u64;
    for s in &slots {
        if let Slot::Set(v) = s {
            n = n.saturating_mul(v.len() as u64);
        }
    }
    Some(n)
}

pub(crate) fn mask_for_each<F>(pattern: &str, f: &mut F) -> u64
where
    F: FnMut(&str, &'static str) -> bool,
{
    let slots = match mask_slots(pattern) {
        Some(s) => s,
        None => return 0,
    };
    let mut tries = 0u64;
    let mut buf = String::new();

    fn rec<F>(slots: &[Slot], idx: usize, buf: &mut String, f: &mut F, tries: &mut u64) -> bool
    where
        F: FnMut(&str, &'static str) -> bool,
    {
        if idx == slots.len() {
            *tries += 1;
            return f(buf, "rule:mask");
        }
        match &slots[idx] {
            Slot::One(c) => {
                buf.push(*c);
                let go = rec(slots, idx + 1, buf, f, tries);
                buf.pop();
                go
            }
            Slot::Set(v) => {
                for &c in v {
                    buf.push(c);
                    if !rec(slots, idx + 1, buf, f, tries) {
                        buf.pop();
                        return false;
                    }
                    buf.pop();
                }
                true
            }
        }
    }

    rec(&slots, 0, &mut buf, f, &mut tries);
    tries
}
