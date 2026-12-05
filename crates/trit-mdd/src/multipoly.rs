//! `Z[x, y, z]` 上的稀疏整数多项式。
//!
//! 变量固定三个（`x` / `y` / `z`），指数是 `u16`，系数是 `i128`。稀疏表示：
//! 只有出现过的指数向量才占位置，所以 `(x+y)^64` 这种稠密的也就 65 项，
//! 而 `x^1000 - y^1000` 这种只占两项。
//!
//! 为什么只做 `Z` 上的多变量：有限域上的多变量残数法没有干净的方案——对单个
//! 变量取模不是理想，Kronecker 代换会把次数从 `d` 抬到 `d^n`，两条路都不比
//! 直接展开省。`Z` 上展开本来就是唯一规范形式，多变量只是把这个形式换成
//! 稀疏 map。
//!
//! 于是单变量成了 `[n, 0, 0]` 的特例：这一层同时承担 `Z[x]` 与 `Z[x,y,z]`，
//! 不再保留两套实现。

use std::collections::{BTreeMap, BTreeSet};
use std::fmt;

/// 变量下标：`0 = x`、`1 = y`、`2 = z`。
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Var(pub u8);

impl Var {
    /// `x`。
    pub const X: Self = Self(0);
    /// `y`。
    pub const Y: Self = Self(1);
    /// `z`。
    pub const Z: Self = Self(2);

    /// 变量名。
    pub fn name(self) -> &'static str {
        const NAMES: [&str; 3] = ["x", "y", "z"];
        NAMES.get(usize::from(self.0)).copied().unwrap_or("?")
    }
}

/// 单项式的指数向量（低维在前，`[x, y, z]`）。
pub type Term = [u16; 3];

/// 整数多项式运算的失败原因。
///
/// 两种：系数越过 `i128`，或指数越过 `u16`。都不是「算错了」，而是
/// 「这个后端回答不了」——上层应当把它当成 `Unknown` 转述。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct IntOverflow {
    /// 出问题的项（指数向量）。
    pub term: Term,
}

impl fmt::Display for IntOverflow {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(
            f,
            "整数系数在 {} 项越过 i128 上限（约 1.7e38）",
            fmt_term(&self.term)
        )
    }
}

impl std::error::Error for IntOverflow {}

/// 把指数向量印成 `x^2*y` 这样；零指数与一次幂都省略。
pub fn fmt_term(term: &Term) -> String {
    const NAMES: [&str; 3] = ["x", "y", "z"];
    let mut out = String::new();
    for (index, &exp) in term.iter().enumerate() {
        if exp == 0 {
            continue;
        }
        if !out.is_empty() {
            out.push('*');
        }
        match exp {
            1 => out.push_str(NAMES[index]),
            _ => {
                out.push_str(NAMES[index]);
                out.push('^');
                out.push_str(&exp.to_string());
            }
        }
    }
    if out.is_empty() {
        out.push('1');
    }
    out
}

/// `Z[x, y, z]` 上的稀疏多项式。
#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct MultiPoly {
    terms: BTreeMap<Term, i128>,
}

impl MultiPoly {
    /// 零多项式。
    pub fn zero() -> Self {
        Self::default()
    }

    /// 常数 1。
    pub fn one() -> Self {
        Self::constant(1)
    }

    /// 常数。
    pub fn constant(value: i128) -> Self {
        let mut terms = BTreeMap::new();
        if value != 0 {
            terms.insert([0, 0, 0], value);
        }
        Self { terms }
    }

    /// 单个变量。
    pub fn var(var: Var) -> Self {
        let mut exp = [0u16; 3];
        exp[usize::from(var.0)] = 1;
        let mut terms = BTreeMap::new();
        terms.insert(exp, 1);
        Self { terms }
    }

    /// 从 `(指数向量, 系数)` 列表构造；零系数丢弃，重复项以最后一次为准。
    pub fn from_terms(terms: &[(Term, i128)]) -> Self {
        let mut out = Self::zero();
        for &(term, coeff) in terms {
            out.insert(term, coeff);
        }
        out
    }

    /// 是否为零。
    pub fn is_zero(&self) -> bool {
        self.terms.is_empty()
    }

    /// 项数。
    pub fn term_count(&self) -> usize {
        self.terms.len()
    }

    /// 指数向量与系数。
    pub fn terms(&self) -> impl Iterator<Item = (&Term, &i128)> {
        self.terms.iter()
    }

    /// 某一项的系数，缺项为 0。
    pub fn coeff(&self, term: &Term) -> i128 {
        self.terms.get(term).copied().unwrap_or(0)
    }

    /// 总次数（所有变量指数之和的最大值）；零多项式没有次数。
    pub fn total_degree(&self) -> Option<usize> {
        self.terms
            .keys()
            .map(|term| term.iter().map(|&e| usize::from(e)).sum())
            .max()
    }

    /// 某一变量的最高次数。
    pub fn degree_in(&self, var: Var) -> Option<u16> {
        self.terms.keys().map(|term| term[usize::from(var.0)]).max()
    }

    fn insert(&mut self, term: Term, value: i128) {
        if value == 0 {
            self.terms.remove(&term);
        } else {
            self.terms.insert(term, value);
        }
    }

    /// 和。
    pub fn add(&self, other: &Self) -> Result<Self, IntOverflow> {
        let keys: BTreeSet<&Term> = self.terms.keys().chain(other.terms.keys()).collect();
        let mut out = Self::zero();
        for term in keys {
            let sum = self
                .coeff(term)
                .checked_add(other.coeff(term))
                .ok_or(IntOverflow { term: *term })?;
            out.insert(*term, sum);
        }
        Ok(out)
    }

    /// 取负。
    pub fn neg(&self) -> Result<Self, IntOverflow> {
        let mut out = Self::zero();
        for (&term, &coeff) in &self.terms {
            out.insert(term, coeff.checked_neg().ok_or(IntOverflow { term })?);
        }
        Ok(out)
    }

    /// 差。
    pub fn sub(&self, other: &Self) -> Result<Self, IntOverflow> {
        self.add(&other.neg()?)
    }

    /// 积。指数逐个相加，任何一项溢出都立刻失败。
    pub fn mul(&self, other: &Self) -> Result<Self, IntOverflow> {
        let mut out = Self::zero();
        for (&lhs_term, &lhs_coeff) in &self.terms {
            for (&rhs_term, &rhs_coeff) in &other.terms {
                let mut term: Term = [0; 3];
                for axis in 0..3 {
                    term[axis] = lhs_term[axis]
                        .checked_add(rhs_term[axis])
                        .ok_or(IntOverflow { term: lhs_term })?;
                }
                let product = lhs_coeff
                    .checked_mul(rhs_coeff)
                    .ok_or(IntOverflow { term })?;
                let sum = out
                    .coeff(&term)
                    .checked_add(product)
                    .ok_or(IntOverflow { term })?;
                out.insert(term, sum);
            }
        }
        Ok(out)
    }

    /// 非负整数次幂，快速幂；平方时跳过最后一次已经超过指数的自乘。
    pub fn pow(&self, exp: usize) -> Result<Self, IntOverflow> {
        let mut acc = Self::one();
        let mut square = self.clone();
        let mut remaining = exp;
        while remaining > 0 {
            if remaining & 1 == 1 {
                acc = acc.mul(&square)?;
            }
            remaining >>= 1;
            if remaining > 0 {
                square = square.mul(&square)?;
            }
        }
        Ok(acc)
    }

    /// 按指数向量的字典序找第一个系数不同的项。
    pub fn first_difference(&self, other: &Self) -> Option<(Term, i128, i128)> {
        let keys: BTreeSet<&Term> = self.terms.keys().chain(other.terms.keys()).collect();
        for term in keys {
            let lhs = self.coeff(term);
            let rhs = other.coeff(term);
            if lhs != rhs {
                return Some((*term, lhs, rhs));
            }
        }
        None
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn fmt_term_omits_zero_and_unit_exponents() {
        assert_eq!(fmt_term(&[0, 0, 0]), "1");
        assert_eq!(fmt_term(&[1, 0, 0]), "x");
        assert_eq!(fmt_term(&[2, 1, 0]), "x^2*y");
        assert_eq!(fmt_term(&[0, 0, 3]), "z^3");
    }

    #[test]
    fn binomial_expansion_in_one_variable() {
        // (x + 1)^4 = x^4 + 4x^3 + 6x^2 + 4x + 1
        let base = MultiPoly::var(Var::X)
            .add(&MultiPoly::one())
            .expect("小规模");
        let expanded = base.pow(4).expect("小规模展开");
        assert_eq!(expanded.term_count(), 5);
        assert_eq!(expanded.coeff(&[2, 0, 0]), 6);
        assert_eq!(expanded.total_degree(), Some(4));
    }

    #[test]
    fn square_of_sum_keeps_cross_term() {
        // (x + y)^2 = x^2 + 2xy + y^2
        let sum = MultiPoly::var(Var::X)
            .add(&MultiPoly::var(Var::Y))
            .expect("小规模");
        let expanded = sum.pow(2).expect("小规模展开");
        assert_eq!(expanded.coeff(&[2, 0, 0]), 1);
        assert_eq!(expanded.coeff(&[1, 1, 0]), 2);
        assert_eq!(expanded.coeff(&[0, 2, 0]), 1);
        assert_eq!(expanded.term_count(), 3);
        assert_eq!(expanded.degree_in(Var::X), Some(2));
        assert_eq!(expanded.degree_in(Var::Z), Some(0));
    }

    #[test]
    fn difference_of_squares_cancels() {
        // (x - y)(x + y) = x^2 - y^2
        let lhs = MultiPoly::var(Var::X)
            .sub(&MultiPoly::var(Var::Y))
            .expect("小规模")
            .mul(
                &MultiPoly::var(Var::X)
                    .add(&MultiPoly::var(Var::Y))
                    .expect("小规模"),
            )
            .expect("小规模");
        assert_eq!(lhs.coeff(&[2, 0, 0]), 1);
        assert_eq!(lhs.coeff(&[0, 2, 0]), -1);
        assert_eq!(lhs.term_count(), 2);
    }

    #[test]
    fn zero_coefficients_are_dropped() {
        let poly = MultiPoly::constant(5)
            .sub(&MultiPoly::constant(5))
            .expect("小规模");
        assert!(poly.is_zero());
        assert_eq!(poly.total_degree(), None);
    }

    #[test]
    fn difference_locates_first_term() {
        let lhs = MultiPoly::var(Var::X).pow(2).expect("小规模");
        let rhs = MultiPoly::var(Var::Y).pow(2).expect("小规模");
        // 字典序上 [0,2,0] 先于 [2,0,0]：y^2 项先被看到。
        assert_eq!(lhs.first_difference(&rhs), Some(([0, 2, 0], 0, 1)));
        assert_eq!(lhs.first_difference(&lhs), None);
    }

    #[test]
    fn overflow_is_reported_not_wrapped() {
        // (x + 1)^200 的中间系数 C(200,100) 约 9e58，远超 i128。
        let base = MultiPoly::var(Var::X)
            .add(&MultiPoly::one())
            .expect("小规模");
        assert!(base.pow(200).is_err());
    }

    #[test]
    fn pow_skips_pointless_last_square() {
        // (x+1)^128 最大系数 C(128,64) ≈ 2.4e37，仍在 i128 内；
        // 若平方到 ^256 再乘，就会在这个用例上误报溢出。
        let base = MultiPoly::var(Var::X)
            .add(&MultiPoly::one())
            .expect("小规模");
        let expanded = base.pow(128).expect("128 次二项展开应在 i128 内");
        assert_eq!(expanded.total_degree(), Some(128));
        assert!(expanded.coeff(&[64, 0, 0]) > 0);
        assert!(expanded.coeff(&[64, 0, 0]) < i128::MAX / 2);
    }
}
