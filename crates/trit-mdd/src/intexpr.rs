//! `Z[x]` 上的多项式表达式与恒等式判定。
//!
//! 这一层的判定是**精确**的：`Z` 上两个多项式相等，就是每一项系数都相等。
//! 它同时也是最贵的——必须展开。所以它被放在需要「整数级结论」时才走的路径上，
//! 而不是默认路径。
//!
//! 判定结果只有三种：证成（附带两侧的展开式，本身就是证书）、证伪（附带首个
//! 不同的次数与两侧系数）、判不了（系数越过 `i128`）。第三种不是失败，是
//! 「这个后端回答不了」，由上层提示换后端或缩小规模。

use crate::intpoly::{IntOverflow, IntPoly};

/// `Z[x]` 上的多项式表达式（未展开）。
#[derive(Debug, Clone, PartialEq, Eq, Hash)]
pub enum IntExpr {
    /// 整数常数。
    Const(i128),
    /// 变量 `x`。
    X,
    /// 两项之和。
    Add(Box<Self>, Box<Self>),
    /// 取负。
    Neg(Box<Self>),
    /// 两项之积。
    Mul(Box<Self>, Box<Self>),
    /// 非负整数次幂。
    Pow(Box<Self>, usize),
}

impl IntExpr {
    /// 常数项。
    pub fn constant(value: i128) -> Self {
        Self::Const(value)
    }

    /// 和。
    pub fn plus(lhs: Self, rhs: Self) -> Self {
        Self::Add(Box::new(lhs), Box::new(rhs))
    }

    /// 差。
    pub fn minus(lhs: Self, rhs: Self) -> Self {
        Self::Add(Box::new(lhs), Box::new(Self::Neg(Box::new(rhs))))
    }

    /// 积。
    pub fn times(lhs: Self, rhs: Self) -> Self {
        Self::Mul(Box::new(lhs), Box::new(rhs))
    }

    /// 幂。
    pub fn pow(base: Self, exp: usize) -> Self {
        Self::Pow(Box::new(base), exp)
    }

    /// 结构性次数上界：不展开，按运算规则累加。
    ///
    /// 与有限域后端不同，这里不做保守裁剪——它只是给「展开会有多大」一个
    /// 预估，用于报错文案；判定本身仍以展开结果为准。
    pub fn degree_bound(&self) -> usize {
        match self {
            Self::Const(_) => 0,
            Self::X => 1,
            Self::Add(lhs, rhs) => lhs.degree_bound().max(rhs.degree_bound()),
            Self::Neg(inner) => inner.degree_bound(),
            Self::Mul(lhs, rhs) => lhs.degree_bound().saturating_add(rhs.degree_bound()),
            Self::Pow(base, exp) => base.degree_bound().saturating_mul(*exp),
        }
    }

    /// 展开成整数多项式。系数溢出时报 `IntOverflow`。
    pub fn eval(&self) -> Result<IntPoly, IntOverflow> {
        match self {
            Self::Const(value) => Ok(IntPoly::constant(*value)),
            Self::X => Ok(IntPoly::x()),
            Self::Add(lhs, rhs) => lhs.eval()?.add(&rhs.eval()?),
            Self::Neg(inner) => inner.eval()?.neg(),
            Self::Mul(lhs, rhs) => lhs.eval()?.mul(&rhs.eval()?),
            Self::Pow(base, exp) => base.eval()?.pow(*exp),
        }
    }
}

/// `Z[x]` 恒等式的判定结果。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum IntVerdict {
    /// 两侧展开后逐项相等。展开式本身就是证书。
    Proven { expanded: IntPoly },
    /// 首个系数不同的次数与两侧的值。
    Refuted { degree: usize, lhs: i128, rhs: i128 },
    /// 展开时系数越过 `i128`，这个后端给不出结论。
    Unknown { reason: IntOverflow },
}

/// 判定 `lhs ≡ rhs` 在 `Z[x]` 上是否成立。
///
/// 两侧都必须能完整展开到 `i128` 内；只要一侧溢出就报 `Unknown`，
/// 不会因为「另一边算完了」就给出半个结论。
pub fn prove_int_identity(lhs: &IntExpr, rhs: &IntExpr) -> IntVerdict {
    let left = match lhs.eval() {
        Ok(poly) => poly,
        Err(reason) => return IntVerdict::Unknown { reason },
    };
    let right = match rhs.eval() {
        Ok(poly) => poly,
        Err(reason) => return IntVerdict::Unknown { reason },
    };
    match left.first_difference(&right) {
        None => IntVerdict::Proven { expanded: left },
        Some((degree, l, r)) => IntVerdict::Refuted {
            degree,
            lhs: l,
            rhs: r,
        },
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn square_of_sum() -> (IntExpr, IntExpr) {
        let lhs = IntExpr::pow(IntExpr::plus(IntExpr::X, IntExpr::constant(1)), 2);
        let rhs = IntExpr::plus(
            IntExpr::plus(
                IntExpr::pow(IntExpr::X, 2),
                IntExpr::times(IntExpr::constant(2), IntExpr::X),
            ),
            IntExpr::constant(1),
        );
        (lhs, rhs)
    }

    #[test]
    fn degree_bound_is_structural() {
        let (lhs, rhs) = square_of_sum();
        assert_eq!(lhs.degree_bound(), 2);
        assert_eq!(rhs.degree_bound(), 2);
        let cube = IntExpr::pow(IntExpr::plus(IntExpr::X, IntExpr::constant(1)), 9);
        assert_eq!(cube.degree_bound(), 9);
    }

    #[test]
    fn square_of_sum_is_proven() {
        let (lhs, rhs) = square_of_sum();
        match prove_int_identity(&lhs, &rhs) {
            IntVerdict::Proven { expanded } => {
                assert_eq!(expanded.coeffs(), &[1, 2, 1]);
            }
            other => panic!("应证成，实际 {other:?}"),
        }
    }

    #[test]
    fn frobenius_is_refuted_over_integers() {
        // (x+1)^128 ≡ x^128+1 在 GF(2) 上成立，在 Z 上不成立：x^64 的系数是 C(128,64)。
        let lhs = IntExpr::pow(IntExpr::plus(IntExpr::X, IntExpr::constant(1)), 128);
        let rhs = IntExpr::plus(IntExpr::pow(IntExpr::X, 128), IntExpr::constant(1));
        match prove_int_identity(&lhs, &rhs) {
            IntVerdict::Refuted { degree, lhs, rhs } => {
                assert_eq!(degree, 1, "首个不同项应是 x^1（两端 x^0 与 x^128 相同）");
                assert_eq!(lhs, 128);
                assert_eq!(rhs, 0);
            }
            other => panic!("应证伪，实际 {other:?}"),
        }
    }

    #[test]
    fn subtraction_is_negation() {
        // (x - 1)(x + 1) = x^2 - 1
        let lhs = IntExpr::times(
            IntExpr::minus(IntExpr::X, IntExpr::constant(1)),
            IntExpr::plus(IntExpr::X, IntExpr::constant(1)),
        );
        let rhs = IntExpr::minus(IntExpr::pow(IntExpr::X, 2), IntExpr::constant(1));
        assert!(matches!(
            prove_int_identity(&lhs, &rhs),
            IntVerdict::Proven { .. }
        ));
    }

    #[test]
    fn overflow_becomes_unknown() {
        let lhs = IntExpr::pow(IntExpr::plus(IntExpr::X, IntExpr::constant(1)), 200);
        let rhs = IntExpr::X;
        assert!(matches!(
            prove_int_identity(&lhs, &rhs),
            IntVerdict::Unknown { .. }
        ));
    }
}
