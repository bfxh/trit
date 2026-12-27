//! `TriVec` 的 GF(3) 线性接口：双位平面直接当 F₃ 向量用。
//!
//! 约定：`False = 0`、`True = 1`、`Unknown = 2`（即平衡 trit `-1 ≡ 2`）。
//! 这跟 `TriVec` 存储的两张位平面一一对应：`ones` 是 digit-1 平面，
//! `unknowns` 是 digit-2 平面，因此点积/加权和可以直接按 64-bit 字做
//! 位运算 + `popcount`，不必展开成 `&[Trit]` 或逐元素取模。

use crate::bulk::TriVec;
use crate::value::Ternary;

/// 把模 3 余数还原成 F₃ 约定的 `Ternary`（0→False, 1→True, 2→Unknown）。
#[inline(always)]
const fn residue_to_ternary(residue: usize) -> Ternary {
    match residue % 3 {
        0 => Ternary::False,
        1 => Ternary::True,
        _ => Ternary::Unknown,
    }
}

impl TriVec {
    /// 所有 trit 的 F₃ 和（`False=0, True=1, Unknown=2`），即 `Σ x_i mod 3`。
    ///
    /// 只需两次 `popcount` 归约，不展开逐元素循环。
    pub fn sum_mod3(&self) -> Ternary {
        let ones: usize = self.ones().iter().map(|w| w.count_ones() as usize).sum();
        let twos: usize = self
            .unknowns()
            .map_or(0, |words| words.iter().map(|w| w.count_ones() as usize).sum());
        residue_to_ternary((ones % 3 + 2 * (twos % 3)) % 3)
    }

    /// 逐位 F₃ 点积 `Σ x_i · w_i mod 3`，权重也用 `TriVec` 双平面打包。
    ///
    /// 两个向量长度必须相同。每个 64-bit 字只需两次 `popcount`：
    /// `(1,1)` / `(2,2)` 贡献 1，`(1,2)` / `(2,1)` 贡献 2（`= -1`）。
    pub fn dot_mod3(&self, weights: &Self) -> Ternary {
        assert_eq!(self.len(), weights.len(), "F3 dot 长度不一致");
        let xs = self.ones();
        let ws = weights.ones();
        let xn_all = self.unknowns().unwrap_or(&[]);
        let wn_all = weights.unknowns().unwrap_or(&[]);
        let mut same = 0usize;
        let mut diff = 0usize;
        for i in 0..xs.len() {
            let x1 = xs[i];
            let x2 = xn_all.get(i).copied().unwrap_or(0);
            let w1 = ws[i];
            let w2 = wn_all.get(i).copied().unwrap_or(0);
            let product_one = (x1 & w1) | (x2 & w2);
            let product_two = (x1 & w2) | (x2 & w1);
            same += product_one.count_ones() as usize;
            diff += product_two.count_ones() as usize;
        }
        residue_to_ternary((same % 3 + 2 * (diff % 3)) % 3)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn scalar_digit(t: Ternary) -> usize {
        match t {
            Ternary::False => 0,
            Ternary::True => 1,
            Ternary::Unknown => 2,
        }
    }

    fn from_digit(d: usize) -> Ternary {
        match d % 3 {
            0 => Ternary::False,
            1 => Ternary::True,
            _ => Ternary::Unknown,
        }
    }

    #[test]
    fn sum_mod3_matches_scalar_across_lengths() {
        for len in [0usize, 1, 5, 63, 64, 65, 127, 130, 257] {
            for seed in 0..7usize {
                let values: Vec<Ternary> = (0..len)
                    .map(|i| from_digit(i * 5 + seed * 7 + i / 3))
                    .collect();
                let tv = TriVec::from_ternary(&values);
                let scalar = values
                    .iter()
                    .fold(0usize, |acc, &t| (acc + scalar_digit(t)) % 3);
                assert_eq!(tv.sum_mod3(), from_digit(scalar), "len {len} seed {seed}");
            }
        }
    }

    #[test]
    fn dot_mod3_matches_scalar_across_lengths() {
        for len in [0usize, 1, 5, 63, 64, 65, 129, 256] {
            for seed in 0..5usize {
                let xs: Vec<Ternary> = (0..len)
                    .map(|i| from_digit(i * 3 + seed * 11 + 1))
                    .collect();
                let ws: Vec<Ternary> = (0..len)
                    .map(|i| from_digit(i * 7 + seed * 5 + 2))
                    .collect();
                let scalar = xs
                    .iter()
                    .zip(&ws)
                    .fold(0usize, |acc, (&x, &w)| {
                        (acc + scalar_digit(x) * scalar_digit(w)) % 3
                    });
                let got = TriVec::from_ternary(&xs).dot_mod3(&TriVec::from_ternary(&ws));
                assert_eq!(got, from_digit(scalar), "len {len} seed {seed}");
            }
        }
    }

    #[test]
    #[should_panic(expected = "F3 dot 长度不一致")]
    fn dot_mod3_rejects_length_mismatch() {
        let a = TriVec::from_ternary(&[Ternary::True]);
        let b = TriVec::from_ternary(&[Ternary::True, Ternary::False]);
        let _ = a.dot_mod3(&b);
    }

    #[test]
    fn handles_all_zero_unknown_planes() {
        let zeros = TriVec::from_ternary(&[Ternary::False; 70]);
        let ones = TriVec::from_ternary(&[Ternary::True; 70]);
        assert_eq!(zeros.dot_mod3(&ones), Ternary::False);
        assert_eq!(ones.dot_mod3(&ones), from_digit(70 % 3));
        assert_eq!(ones.sum_mod3(), from_digit(70 % 3));
        let unknowns = TriVec::from_ternary(&[Ternary::Unknown; 70]);
        assert_eq!(unknowns.dot_mod3(&ones), from_digit(2 * 70 % 3));
        assert_eq!(unknowns.sum_mod3(), from_digit(2 * 70 % 3));
    }
}