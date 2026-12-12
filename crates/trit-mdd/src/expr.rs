//! 多项式表达式（未展开的树）：残数验证的真正输入。
//!
//! 展开后的多项式在 `GF(3)[x]` 上是规范形式——两个相等的多项式直接比系数就完了，
//! 残数法在那种形态下没有任何价值。它只在**不能或不想展开**时才有意义：
//! `(x + 1)^64` 展开是 65 项，但模一个三次多项式只要几十次 trit 乘加。
//!
//! 所以残数层的入口是这里：表达式树 + 结构性的次数上界，逐模求值而不展开。

use crate::residue::{Poly, ResidueError};

/// `GF(3)[x]` 上的多项式表达式。
#[derive(Debug, Clone, PartialEq, Eq, Hash)]
pub enum PolyExpr {
    /// `GF(3)` 常数（`-1`/`0`/`1`）。
    Const(i8),
    /// 变量 `x`。
    X,
    /// 已展开的多项式（低位在前）。
    Leaf(Poly),
    /// 两项之和。
    Add(Box<Self>, Box<Self>),
    /// 两项之积。
    Mul(Box<Self>, Box<Self>),
    /// 非负整数次幂。
    Pow(Box<Self>, usize),
}

impl PolyExpr {
    /// 常数项。
    pub fn constant(value: i8) -> Self {
        Self::Const(value)
    }

    /// 和。
    pub fn plus(lhs: Self, rhs: Self) -> Self {
        Self::Add(Box::new(lhs), Box::new(rhs))
    }

    /// 积。
    pub fn times(lhs: Self, rhs: Self) -> Self {
        Self::Mul(Box::new(lhs), Box::new(rhs))
    }

    /// 幂。
    pub fn pow(base: Self, exp: usize) -> Self {
        Self::Pow(Box::new(base), exp)
    }

    /// 结构性次数上界：不做展开，按运算规则累加。
    ///
    /// 这是证书里「总次数必须超过它」的那个上界；只会高估不会低估，
    /// 高估只会让判定更保守（更容易报 `Unknown`），不会误报恒等。
    pub fn degree_bound(&self) -> usize {
        match self {
            Self::Const(_) => 0,
            Self::X => 1,
            Self::Leaf(poly) => poly.degree().unwrap_or_default(),
            Self::Add(lhs, rhs) => lhs.degree_bound().max(rhs.degree_bound()),
            Self::Mul(lhs, rhs) => lhs.degree_bound().saturating_add(rhs.degree_bound()),
            Self::Pow(base, exp) => base.degree_bound().saturating_mul(*exp),
        }
    }

    /// 完整展开（可能爆炸；只用于小规模的对照实验）。
    pub fn eval(&self) -> Result<Poly, ResidueError> {
        match self {
            Self::Const(value) => Poly::from_coeffs(&[*value]),
            Self::X => Ok(Poly::x()),
            Self::Leaf(poly) => Ok(poly.clone()),
            Self::Add(lhs, rhs) => Ok(lhs.eval()?.add(&rhs.eval()?)),
            Self::Mul(lhs, rhs) => Ok(lhs.eval()?.mul(&rhs.eval()?)),
            Self::Pow(base, exp) => Ok(pow_poly(&base.eval()?, *exp)),
        }
    }

    /// 在商环 `GF(3)[x]/(modulus)` 里求值，不展开。
    pub fn eval_mod(&self, modulus: &Poly) -> Result<Poly, ResidueError> {
        match self {
            Self::Const(value) => Poly::from_coeffs(&[*value])?.rem(modulus),
            Self::X => Poly::x().rem(modulus),
            Self::Leaf(poly) => poly.rem(modulus),
            Self::Add(lhs, rhs) => Ok(lhs.eval_mod(modulus)?.add(&rhs.eval_mod(modulus)?)),
            Self::Mul(lhs, rhs) => lhs
                .eval_mod(modulus)?
                .mul_mod(&rhs.eval_mod(modulus)?, modulus),
            Self::Pow(base, exp) => base.eval_mod(modulus)?.pow_mod(*exp, modulus),
        }
    }
}

fn pow_poly(base: &Poly, mut exp: usize) -> Poly {
    let mut acc = Poly::one();
    let mut square = base.clone();
    while exp > 0 {
        if exp & 1 == 1 {
            acc = acc.mul(&square);
        }
        square = square.mul(&square);
        exp >>= 1;
    }
    acc
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn degree_bound_is_structural() {
        // (x + 1)^3
        let expr = PolyExpr::pow(PolyExpr::plus(PolyExpr::X, PolyExpr::constant(1)), 3);
        assert_eq!(expr.degree_bound(), 3);
        // (x^2 + 1) · (x^2 − 1)
        let prod = PolyExpr::times(
            PolyExpr::plus(PolyExpr::pow(PolyExpr::X, 2), PolyExpr::constant(1)),
            PolyExpr::plus(PolyExpr::pow(PolyExpr::X, 2), PolyExpr::constant(-1)),
        );
        assert_eq!(prod.degree_bound(), 4);
    }

    #[test]
    fn expansion_and_modular_evaluation_agree() {
        let expr = PolyExpr::pow(PolyExpr::plus(PolyExpr::X, PolyExpr::constant(1)), 5);
        let expanded = expr.eval().expect("小规模展开");
        let modulus = Poly::from_coeffs(&[1, 0, 1]).expect("系数合法");
        assert_eq!(
            expr.eval_mod(&modulus).expect("模求值"),
            expanded.rem(&modulus).expect("取余")
        );
    }
}
