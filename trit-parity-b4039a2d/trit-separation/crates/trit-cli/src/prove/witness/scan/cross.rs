//! 有理式的逐变量次数对 `(分子, 分母)`。通分后再累加，所以估出来的是上界。

use crate::prove::PExpr;
use trit_mdd::VAR_COUNT;

use super::degree::Degs;

type Pair = (Degs, Degs);

/// 结构式次数对；`Div` 不再是死路——分子分母各乘对方的分母。
pub(super) fn pair(expr: &PExpr) -> Option<Pair> {
    Some(match expr {
        PExpr::Const(_) => ([0; VAR_COUNT], [0; VAR_COUNT]),
        PExpr::Var(var) => {
            let mut out = [0; VAR_COUNT];
            *out.get_mut(usize::from(var.0))? = 1;
            (out, [0; VAR_COUNT])
        }
        PExpr::Add(a, b) | PExpr::Sub(a, b) => {
            let ((an, ad), (bn, bd)) = (pair(a)?, pair(b)?);
            (over(an, bd, bn, ad), add(ad, bd))
        }
        PExpr::Mul(a, b) => {
            let ((an, ad), (bn, bd)) = (pair(a)?, pair(b)?);
            (add(an, bn), add(ad, bd))
        }
        PExpr::Div(a, b) => {
            let ((an, ad), (bn, bd)) = (pair(a)?, pair(b)?);
            (add(an, bd), add(ad, bn))
        }
        PExpr::Neg(inner) => pair(inner)?,
        PExpr::Pow(base, exp) => {
            let (num, den) = pair(base)?;
            (scale(num, *exp), scale(den, *exp))
        }
    })
}

/// 通分后分子的一项：逐变量取 `max(a + d, b + c)`。
pub(super) fn over(a: Degs, d: Degs, b: Degs, c: Degs) -> Degs {
    let mut out = [0; VAR_COUNT];
    for (slot, index) in out.iter_mut().zip(0..VAR_COUNT) {
        *slot = a[index]
            .saturating_add(d[index])
            .max(b[index].saturating_add(c[index]));
    }
    out
}

fn add(a: Degs, b: Degs) -> Degs {
    let mut out = [0; VAR_COUNT];
    for (slot, (&x, &y)) in out.iter_mut().zip(a.iter().zip(b.iter())) {
        *slot = x.saturating_add(y);
    }
    out
}

fn scale(degrees: Degs, factor: u32) -> Degs {
    degrees.map(|degree| degree.saturating_mul(factor))
}
