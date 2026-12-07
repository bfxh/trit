//! 按次数定边长的完备网格：`d_i + 1` 个点定住一个 `d_i` 次单变量，逐变量归纳。
//!
//! 归纳那一步是这样的：固定其余变量，式子就是一个 `d_i` 次单变量；它有 `d_i + 1` 个根
//! 就恒为零，于是每个系数的多项式也跟着恒为零，逐变量缩到零多项式。所以网格边长只要
//! **等于**次数加一，覆盖就是完备的——不是「多试几个点碰运气」。

use crate::prove::PExpr;
use trit_mdd::VAR_COUNT;

use super::degree::{Degs, degs};
use super::outcome::Outcome;
use super::walk::Grid;

/// 取值列：每个变量按次数取前 `d + 1` 个，幅值不超过 `ceil(d/2)`——值小才不容易溢出。
const SPINE: [i64; 11] = [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5];

/// 两侧逐变量的次数上界。
pub(in crate::prove) fn bounds(left: &PExpr, right: &PExpr) -> Option<Degs> {
    let (lhs, rhs) = (degs(left)?, degs(right)?);
    let mut out = [0; VAR_COUNT];
    for (slot, (&a, &b)) in out.iter_mut().zip(lhs.iter().zip(rhs.iter())) {
        *slot = a.max(b);
    }
    Some(out)
}

/// 网格点数 `Π(d_i + 1)`。超出取值列或预算就返回 `None`——那一档只能抽样。
pub(in crate::prove) fn plan(degs: &Degs, budget: usize) -> Option<usize> {
    let mut points: usize = 1;
    for &degree in degs {
        let need = usize::try_from(degree).ok()?.checked_add(1)?;
        if need > SPINE.len() {
            return None;
        }
        points = points.checked_mul(need)?;
        if points > budget {
            return None;
        }
    }
    Some(points)
}

/// 次数撑得起、预算也够时就穷举完；撑不起返回 `None`，让调用方退回抽样。
pub(in crate::prove) fn run(left: &PExpr, right: &PExpr, budget: usize) -> Option<Outcome> {
    let degs = bounds(left, right)?;
    let points = plan(&degs, budget)?;
    Some(exhaust(left, right, &degs, points))
}

/// 按证书里记下的次数重跑（`--check` 用）：点数还要自洽，篡改过的记录在这里对不上。
pub(in crate::prove) fn rerun(
    left: &PExpr,
    right: &PExpr,
    degs: &Degs,
    points: usize,
) -> Option<Outcome> {
    (plan(degs, points)? == points).then(|| exhaust(left, right, degs, points))
}

fn exhaust(left: &PExpr, right: &PExpr, degs: &Degs, points: usize) -> Outcome {
    let axes: Vec<usize> = (0..VAR_COUNT).filter(|&axis| degs[axis] > 0).collect();
    let picks: Vec<&[i64]> = axes
        .iter()
        .map(|&axis| &SPINE[..=degs[axis] as usize])
        .collect();
    let mut grid = Grid {
        left,
        right,
        point: [0i64; VAR_COUNT],
        failed: 0,
    };
    match grid.walk(&axes, &picks, 0) {
        Some(found) => Outcome::Refuted(found),
        None if grid.failed == 0 => Outcome::Proved {
            points,
            degs: *degs,
        },
        None => Outcome::Incomplete {
            points,
            failed: grid.failed,
        },
    }
}

#[cfg(test)]
#[path = "complete_tests.rs"]
mod tests;
