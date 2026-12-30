//! `Rank` 顺序：按「尾巴常见度」重排块，候选多重集合与 `Word` / `Class` 完全一致。

use super::*;

impl Rules {
    /// 单串变体 → 1/2/3 位数字 → 年份 → 符号类 → 四位数字 → 日期 → 补零四位 → 掩码。
    /// 只改块的先后，不增删候选，所以 J7 的集合比对仍然成立；不含任何训练参数。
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
            for n in lo..hi.min(self.spec.digits.max) {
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

        for n in 1_000..self.spec.digits.max {
            for w in &self.words {
                tries += 1;
                let s = format!("{}{}", w, n);
                if !f(&s, "rule:digits") {
                    return tries;
                }
            }
        }

        if !self.emit_globals(f, &mut tries) {
            return tries;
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
        tries
    }
}
