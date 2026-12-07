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

pub(crate) use emit::check_witness;
pub(super) use emit::{emit_witness, run_witness};
pub(super) use point::render_point;

use super::PExpr;
use trit_mdd::VAR_COUNT;

/// 每个变量试这几个值，组合穷举。留负数是为了让 `x^2` vs `x` 这类反例在 `x = -1`
/// 也能现身；`0` 放第一位，常数项会先暴露。
const POINTS: [i64; 6] = [0, 1, -1, 2, -2, 3];

/// 参与穷举的变量最多四个：六个点四层是 1296 次求值，再多一层就上万次。
/// 超过四个变量时只扫前四个（按下标），剩下的取 0——这一层是采样，不是证明。
const MAX_AXES: usize = 4;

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

/// 穷举赋值点，找第一个两侧不等的位置。
pub(super) fn search(left: &PExpr, right: &PExpr) -> Option<Witness> {
    let mut used = [false; VAR_COUNT];
    left.collect_vars(&mut used);
    right.collect_vars(&mut used);
    let axes: Vec<usize> = (0..VAR_COUNT)
        .filter(|&axis| used[axis])
        .take(MAX_AXES)
        .collect();
    let mut point = [0i64; VAR_COUNT];
    walk(&axes, 0, &mut point, left, right)
}

fn walk(
    axes: &[usize],
    depth: usize,
    point: &mut [i64; VAR_COUNT],
    left: &PExpr,
    right: &PExpr,
) -> Option<Witness> {
    if depth == axes.len() {
        let lhs = eval(left, point);
        let rhs = eval(right, point);
        return match (lhs, rhs) {
            (Some(lhs), Some(rhs)) if lhs != rhs => Some(Witness {
                point: *point,
                lhs,
                rhs,
            }),
            _ => None,
        };
    }
    for &value in &POINTS {
        point[axes[depth]] = value;
        if let Some(found) = walk(axes, depth + 1, point, left, right) {
            return Some(found);
        }
    }
    None
}
