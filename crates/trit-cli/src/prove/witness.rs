//! 赋值反例搜索：代几个小整数进去比数值，不展开。
//!
//! 这一层**只找反例**。找到就是整数上的硬反例——比任何模 `n` 预筛都强，因为
//! 它不需要「`Z` 上成立蕴含模 `n` 上成立」这句单向性来解释一遍。找不到什么都不
//! 说明：恒等式当然处处相等。
//!
//! 成本是几百次求值，所以放在自动流水线的第一站。`(x+1)^1000 = (x+1)^1000` 这种
//! 两侧字面相同的式子会全部通过，接着往下走模 `n` 预筛。也可以显式用 `--witness`
//! 只跑这一层：那时找不到反例就是「判不了」，不是一个较弱的证成。

mod emit;
mod point;
mod scan;

pub(crate) use emit::check_witness;
pub(super) use emit::{emit_witness, run_witness};
pub(super) use point::render_point;
pub(super) use scan::search;

use super::PExpr;
use trit_mdd::VAR_COUNT;

/// 每个变量试这几个值，组合穷举。留负数是为了让 `x^2` vs `x` 这类反例在 `x = -1`
/// 也能现身；`0` 放第一位，常数项会先暴露。
const POINTS: [i64; 6] = [0, 1, -1, 2, -2, 3];

pub(super) struct Witness {
    pub(super) point: [i64; VAR_COUNT],
    pub(super) lhs: i128,
    pub(super) rhs: i128,
}

/// 在一个点上求值。溢出、除零、除不尽都返回 `None`：这些位置不算反例。
pub(super) fn eval(expr: &PExpr, point: &[i64; VAR_COUNT]) -> Option<i128> {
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
