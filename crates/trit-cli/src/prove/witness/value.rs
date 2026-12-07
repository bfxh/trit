//! 赋值点、两侧的值，以及表达式在一个点上的求值。

use crate::prove::PExpr;
use trit_mdd::VAR_COUNT;

pub(in crate::prove) struct Witness {
    pub(super) point: [i64; VAR_COUNT],
    pub(super) lhs: i128,
    pub(super) rhs: i128,
}

impl Witness {
    pub(super) fn at(point: [i64; VAR_COUNT], lhs: i128, rhs: i128) -> Self {
        Self { point, lhs, rhs }
    }
}

/// 在一个点上求值。溢出、除零、除不尽都返回 `None`：这些位置不算反例。
pub(in crate::prove) fn eval(expr: &PExpr, point: &[i64; VAR_COUNT]) -> Option<i128> {
    match expr {
        PExpr::Const(value) => Some(i128::from(*value)),
        PExpr::Var(var) => Some(i128::from(point[usize::from(var.0)])),
        PExpr::Add(a, b) => eval(a, point)?.checked_add(eval(b, point)?),
        PExpr::Sub(a, b) => eval(a, point)?.checked_sub(eval(b, point)?),
        PExpr::Mul(a, b) => eval(a, point)?.checked_mul(eval(b, point)?),
        PExpr::Neg(inner) => eval(inner, point)?.checked_neg(),
        PExpr::Pow(base, exp) => {
            let base = eval(base, point)?;
            let mut acc: i128 = 1;
            let mut square = base;
            let mut remaining = *exp;
            while remaining > 0 {
                if remaining & 1 == 1 {
                    acc = acc.checked_mul(square)?;
                }
                remaining >>= 1;
                if remaining > 0 {
                    square = square.checked_mul(square)?;
                }
            }
            Some(acc)
        }
        PExpr::Div(a, b) => {
            let lhs = eval(a, point)?;
            let rhs = eval(b, point)?;
            if rhs == 0 || lhs.checked_rem(rhs)? != 0 {
                None
            } else {
                Some(lhs / rhs)
            }
        }
    }
}
