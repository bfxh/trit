//! 递归穷举：按轴依次赋值，走到叶子上求值比较。

use crate::prove::PExpr;
use crate::prove::witness::{Witness, eval};
use trit_mdd::VAR_COUNT;

pub(super) fn walk(
    axes: &[usize],
    values: &[i64],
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
    for &value in values {
        point[axes[depth]] = value;
        if let Some(found) = walk(axes, values, depth + 1, point, left, right) {
            return Some(found);
        }
    }
    None
}
