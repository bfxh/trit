//! 按次数定边长的完备网格：`d_i + 1` 个点定住一个 `d_i` 次单变量，逐变量归纳。
//!
//! 归纳那一步是这样的：固定其余变量，式子就是一个 `d_i` 次单变量；它有 `d_i + 1` 个根
//! 就恒为零，于是每个系数的多项式也跟着恒为零，逐变量缩到零多项式。所以网格边长只要
//! **等于**次数加一，覆盖就是完备的——不是「多试几个点碰运气」。

use crate::prove::PExpr;
use trit_mdd::VAR_COUNT;

use super::cross;
use super::degree::Degs;
use super::outcome::Outcome;
use super::spine::{column, plan};
use super::walk::Grid;

/// 两侧交叉相乘 `num_l * den_r - num_r * den_l` 后的逐变量次数上界。含除法也照样有界。
/// 两侧结构相同时差就是零多项式，直接给 0 次——一整张网格省成 1 个点。
pub(in crate::prove) fn bounds(left: &PExpr, right: &PExpr) -> Option<Degs> {
    if left == right {
        return Some([0; VAR_COUNT]);
    }
    let ((ln, ld), (rn, rd)) = (cross::pair(left)?, cross::pair(right)?);
    Some(cross::over(ln, rd, rn, ld))
}

/// 次数撑得起、预算也够时就穷举完；撑不起返回 `None`，让调用方退回抽样。
pub(in crate::prove) fn run(left: &PExpr, right: &PExpr, budget: usize) -> Option<Outcome> {
    let degs = bounds(left, right)?;
    Some(exhaust(left, right, &degs, plan(&degs, budget)?))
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
    let picks: Vec<Vec<i64>> = axes
        .iter()
        .map(|&axis| column(degs[axis] as usize + 1))
        .collect();
    let mut grid = Grid {
        left,
        right,
        point: [0i64; VAR_COUNT],
        failed: 0,
        usable: 0,
    };
    match grid.walk(&axes, &picks, 0) {
        Some(found) => Outcome::Refuted(found),
        None if grid.usable == 0 => Outcome::Incomplete {
            points,
            failed: points,
        },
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
