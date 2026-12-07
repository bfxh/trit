//! 每个变量的次数上界：完备网格的边长由它定。
//!
//! 只沿表达式树累加（`x*x` 次数相加、`(x+y)^3` 乘以 3），不展开，所以是**上界**。估松了
//! 只是网格大一点，判得照样对；估小了会把网格切短，那才会把不等判成相等。

use crate::prove::PExpr;
use trit_mdd::VAR_COUNT;

pub(super) type Degs = [u32; VAR_COUNT];

/// 逐变量的次数上界；有除法就是有理式，没有次数可谈，返回 `None`。
pub(super) fn degs(expr: &PExpr) -> Option<Degs> {
    match expr {
        PExpr::Const(_) => Some([0; VAR_COUNT]),
        PExpr::Var(var) => {
            let mut out = [0; VAR_COUNT];
            *out.get_mut(usize::from(var.0))? = 1;
            Some(out)
        }
        PExpr::Add(a, b) | PExpr::Sub(a, b) => {
            let (a, b) = (degs(a)?, degs(b)?);
            let mut out = [0; VAR_COUNT];
            for (slot, (&a, &b)) in out.iter_mut().zip(a.iter().zip(b.iter())) {
                *slot = a.max(b);
            }
            Some(out)
        }
        PExpr::Mul(a, b) => {
            let (a, b) = (degs(a)?, degs(b)?);
            let mut out = [0; VAR_COUNT];
            for (slot, (&a, &b)) in out.iter_mut().zip(a.iter().zip(b.iter())) {
                *slot = a.saturating_add(b);
            }
            Some(out)
        }
        PExpr::Pow(base, exp) => Some(degs(base)?.map(|degree| degree.saturating_mul(*exp))),
        PExpr::Neg(inner) => degs(inner),
        PExpr::Div(..) => None,
    }
}
