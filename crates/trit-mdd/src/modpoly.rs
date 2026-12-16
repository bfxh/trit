//! `Z/nZ[x,y,z]` 上的多项式：系数 `u64`，每步运算后取模。
//!
//! 存在的理由是补一层：`Z[x,y,z]` 必须展开，且系数一经越过 `i128` 就报 `Unknown`；
//! `GF(2)` / `GF(3)` 又太弱（`x^3 ≡ x` 在 GF(3) 上成立）。`Z/nZ` 既不溢出，也比特征
//! 2/3 的域更可信——在 `Z` 上成立蕴含在 `Z/nZ` 上成立，所以 `Z/nZ` 上的**证伪**可以
//! 原样采信；反过来不行，那是「更弱的后端」这个说法的确切含义。
//!
//! 模数不要求是素数：多项式环上的恒等式判定只看环运算，`Z/4Z` 也照样能判。
//! 但别把它和 `GF(4)` 混为一谈——前者是环不是域，`2 · 2 = 0` 而 `2 ≠ 0`。

use std::collections::{BTreeMap, BTreeSet};
use std::fmt;

use crate::intexpr::IntExpr;
use crate::term::{Term, VAR_COUNT, Var, fmt_term};

/// 项数上限：`(x+y+z)^100` 是 5151 项，`^1000` 是 50 万项；再往上没有实际意义。
const MAX_TERMS: usize = 2_000_000;

/// `Z/nZ` 上的稀疏多项式。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ModPoly {
    modulus: u64,
    terms: BTreeMap<Term, u64>,
}

/// `ModPoly` 算不下去的三种原因。都不是「算错了」，是这个后端回答不了。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ModError {
    /// 模数必须 ≥ 2。
    BadModulus(u64),
    /// 某个指数超出 `u16`。
    ExponentOverflow { term: Term },
    /// 展开后的项数超过两百万项的上限。
    TooManyTerms(usize),
}

impl fmt::Display for ModError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::BadModulus(value) => write!(f, "模数必须 ≥ 2，收到 {value}"),
            Self::ExponentOverflow { term } => {
                write!(f, "{} 的指数超出 u16", fmt_term(term))
            }
            Self::TooManyTerms(count) => write!(f, "展开超过 {count} 项，放弃"),
        }
    }
}

impl fmt::Display for ModPoly {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        if self.terms.is_empty() {
            return f.write_str("0");
        }
        let mut first = true;
        for (term, coeff) in self.terms.iter().rev() {
            let body = if *term == [0; VAR_COUNT] {
                coeff.to_string()
            } else if *coeff == 1 {
                fmt_term(term)
            } else {
                format!("{coeff}*{}", fmt_term(term))
            };
            if first {
                first = false;
            } else {
                f.write_str(" + ")?;
            }
            f.write_str(&body)?;
        }
        Ok(())
    }
}

impl ModPoly {
    fn new(modulus: u64) -> Result<Self, ModError> {
        if modulus < 2 {
            return Err(ModError::BadModulus(modulus));
        }
        Ok(Self {
            modulus,
            terms: BTreeMap::new(),
        })
    }

    /// 常数项，按 `rem_euclid` 归一，负数也能用。
    pub fn constant(modulus: u64, value: i128) -> Result<Self, ModError> {
        let mut poly = Self::new(modulus)?;
        let reduced = value.rem_euclid(i128::from(modulus)) as u64;
        if reduced != 0 {
            poly.terms.insert([0; VAR_COUNT], reduced);
        }
        Ok(poly)
    }

    pub fn var(modulus: u64, var: Var) -> Result<Self, ModError> {
        let mut poly = Self::new(modulus)?;
        let mut term: Term = [0; VAR_COUNT];
        term[usize::from(var.0)] = 1;
        poly.terms.insert(term, 1);
        Ok(poly)
    }

    pub fn modulus(&self) -> u64 {
        self.modulus
    }

    pub fn is_zero(&self) -> bool {
        self.terms.is_empty()
    }

    pub fn term_count(&self) -> usize {
        self.terms.len()
    }

    pub fn terms(&self) -> impl Iterator<Item = (&Term, &u64)> {
        self.terms.iter()
    }

    pub fn coeff(&self, term: &Term) -> u64 {
        self.terms.get(term).copied().unwrap_or(0)
    }

    pub fn total_degree(&self) -> Option<usize> {
        self.terms
            .keys()
            .map(|term| term.iter().map(|&exp| usize::from(exp)).sum())
            .max()
    }

    pub fn add(&self, other: &Self) -> Result<Self, ModError> {
        let mut out = self.clone();
        for (&term, &value) in &other.terms {
            let sum = (u128::from(out.coeff(&term)) + u128::from(value)) % u128::from(self.modulus);
            out.insert(term, sum as u64);
        }
        out.check_size()?;
        Ok(out)
    }

    /// 取负：`0` 仍是 `0`，其余是 `n - a`。
    pub fn neg(&self) -> Self {
        let mut out = self.clone();
        for value in out.terms.values_mut() {
            *value = if *value == 0 {
                0
            } else {
                self.modulus - *value
            };
        }
        out
    }

    pub fn sub(&self, other: &Self) -> Result<Self, ModError> {
        self.add(&other.neg())
    }

    pub fn mul(&self, other: &Self) -> Result<Self, ModError> {
        let modulus = u128::from(self.modulus);
        let mut out = Self::new(self.modulus)?;
        for (&left_term, &left_coeff) in &self.terms {
            for (&right_term, &right_coeff) in &other.terms {
                let mut term: Term = [0; VAR_COUNT];
                for index in 0..VAR_COUNT {
                    term[index] = left_term[index]
                        .checked_add(right_term[index])
                        .ok_or(ModError::ExponentOverflow { term: left_term })?;
                }
                let product = (u128::from(left_coeff) * u128::from(right_coeff)) % modulus;
                let sum = (u128::from(out.coeff(&term)) + product) % modulus;
                out.insert(term, sum as u64);
            }
            out.check_size()?;
        }
        Ok(out)
    }

    /// 非负整数次幂，快速幂；每步都取模，所以不会溢出。
    pub fn pow(&self, exp: usize) -> Result<Self, ModError> {
        let mut acc = Self::constant(self.modulus, 1)?;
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
    pub fn first_difference(&self, other: &Self) -> Option<(Term, u64, u64)> {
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

    fn insert(&mut self, term: Term, value: u64) {
        if value == 0 {
            self.terms.remove(&term);
        } else {
            self.terms.insert(term, value);
        }
    }

    fn check_size(&self) -> Result<(), ModError> {
        if self.terms.len() > MAX_TERMS {
            return Err(ModError::TooManyTerms(self.terms.len()));
        }
        Ok(())
    }
}

/// 把 `IntExpr` 展开到 `Z/nZ`：每步取模，所以不会像 `IntExpr::eval` 那样撞上 `i128`。
///
/// 这条路径的结论弱于 `eval`：在 `Z` 上成立蕴含在这里成立，反之不成立。
/// 但它的**反例**是可采信的——这里不等，整数上一定不等。
pub fn expand(expr: &IntExpr, modulus: u64) -> Result<ModPoly, ModError> {
    match expr {
        IntExpr::Const(value) => ModPoly::constant(modulus, *value),
        IntExpr::Var(var) => ModPoly::var(modulus, *var),
        IntExpr::Add(lhs, rhs) => expand(lhs, modulus)?.add(&expand(rhs, modulus)?),
        IntExpr::Neg(inner) => Ok(expand(inner, modulus)?.neg()),
        IntExpr::Mul(lhs, rhs) => expand(lhs, modulus)?.mul(&expand(rhs, modulus)?),
        IntExpr::Pow(base, exp) => expand(base, modulus)?.pow(*exp),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn x(modulus: u64) -> ModPoly {
        ModPoly::var(modulus, Var::X).expect("合法模数")
    }

    fn one(modulus: u64) -> ModPoly {
        ModPoly::constant(modulus, 1).expect("合法模数")
    }

    fn plus(lhs: ModPoly, rhs: ModPoly) -> ModPoly {
        lhs.add(&rhs).expect("小规模")
    }

    #[test]
    fn binomial_expansion_mod_5() {
        // (x+1)^2 = x^2 + 2x + 1，在 Z/5Z 上系数原样。
        let lhs = plus(x(5), one(5)).pow(2).expect("小规模");
        let rhs = plus(
            plus(x(5).pow(2).expect("小规模"), one(5)),
            ModPoly::constant(5, 2)
                .expect("合法")
                .mul(&x(5))
                .expect("小规模"),
        );
        assert!(lhs.first_difference(&rhs).is_none());
        assert_eq!(lhs.coeff(&[1, 0, 0, 0, 0, 0, 0, 0]), 2);
    }

    #[test]
    fn frobenius_holds_mod_2() {
        // (x+1)^2 = x^2 + 1 在 Z/2Z 上成立：交叉项系数 2 ≡ 0。
        let lhs = plus(x(2), one(2)).pow(2).expect("小规模");
        let rhs = plus(x(2).pow(2).expect("小规模"), one(2));
        assert!(lhs.first_difference(&rhs).is_none());
    }

    #[test]
    fn frobenius_fails_mod_3() {
        // 同一个式子在 Z/3Z 上不成立：系数 2 不是 0。
        let lhs = plus(x(3), one(3)).pow(2).expect("小规模");
        let rhs = plus(x(3).pow(2).expect("小规模"), one(3));
        assert_eq!(
            lhs.first_difference(&rhs),
            Some(([1, 0, 0, 0, 0, 0, 0, 0], 2, 0))
        );
    }

    #[test]
    fn freshmans_dream_holds_mod_3_for_cubes() {
        // (x+1)^3 = x^3 + 3x^2 + 3x + 1 ≡ x^3 + 1 (mod 3)。
        let lhs = plus(x(3), one(3)).pow(3).expect("小规模");
        let rhs = plus(x(3).pow(3).expect("小规模"), one(3));
        assert!(lhs.first_difference(&rhs).is_none());
    }

    #[test]
    fn negative_constants_are_normalized() {
        // -1 在 Z/5Z 上是 4。
        let minus_one = ModPoly::constant(5, -1).expect("合法");
        assert_eq!(minus_one.coeff(&[0; VAR_COUNT]), 4);
    }
    #[test]
    fn bad_modulus_is_rejected() {
        assert_eq!(ModPoly::constant(1, 1), Err(ModError::BadModulus(1)));
        assert_eq!(ModPoly::constant(0, 1), Err(ModError::BadModulus(0)));
    }
    #[test]
    fn composite_modulus_still_judges() {
        // Z/4Z 不是域，但恒等式判定照样成立：(x+2)^2 = x^2 + 4x + 4 ≡ x^2。
        let lhs = plus(x(4), ModPoly::constant(4, 2).expect("合法"))
            .pow(2)
            .expect("小规模");
        let rhs = x(4).pow(2).expect("小规模");
        assert!(lhs.first_difference(&rhs).is_none());
    }
    #[test]
    fn zero_coefficients_are_dropped() {
        // x - x = 0：项表里不该留下一个系数为 0 的键。
        let diff = x(7).sub(&x(7)).expect("小规模");
        assert!(diff.is_zero());
        assert_eq!(diff.term_count(), 0);
    }
}
