//! 有理式求值：一路只算分子分母对，不做除法，也不要求除得尽。

use crate::prove::PExpr;
use trit_mdd::VAR_COUNT;

use super::value::Frac;

pub(in crate::prove) fn eval(expr: &PExpr, point: &[i64; VAR_COUNT]) -> Option<Frac> {
    match expr {
        PExpr::Const(value) => Frac::new(i128::from(*value), 1),
        PExpr::Var(var) => Frac::new(i128::from(point[usize::from(var.0)]), 1),
        PExpr::Add(a, b) | PExpr::Sub(a, b) => {
            let (a, b) = (eval(a, point)?, eval(b, point)?);
            let (left, right) = (a.num.checked_mul(b.den)?, b.num.checked_mul(a.den)?);
            let num = if matches!(expr, PExpr::Add(..)) {
                left.checked_add(right)?
            } else {
                left.checked_sub(right)?
            };
            Frac::new(num, a.den.checked_mul(b.den)?)
        }
        PExpr::Mul(a, b) => {
            let (a, b) = (eval(a, point)?, eval(b, point)?);
            Frac::new(a.num.checked_mul(b.num)?, a.den.checked_mul(b.den)?)
        }
        PExpr::Div(a, b) => {
            let (a, b) = (eval(a, point)?, eval(b, point)?);
            Frac::new(a.num.checked_mul(b.den)?, a.den.checked_mul(b.num)?)
        }
        PExpr::Neg(inner) => {
            let inner = eval(inner, point)?;
            Frac::new(inner.num.checked_neg()?, inner.den)
        }
        PExpr::Pow(base, exp) => {
            let base = eval(base, point)?;
            let (mut num, mut den) = (1i128, 1i128);
            let (mut square_num, mut square_den) = (base.num, base.den);
            let mut remaining = *exp;
            while remaining > 0 {
                if remaining & 1 == 1 {
                    num = num.checked_mul(square_num)?;
                    den = den.checked_mul(square_den)?;
                }
                remaining >>= 1;
                if remaining > 0 {
                    square_num = square_num.checked_mul(square_num)?;
                    square_den = square_den.checked_mul(square_den)?;
                }
            }
            Frac::new(num, den)
        }
    }
}
