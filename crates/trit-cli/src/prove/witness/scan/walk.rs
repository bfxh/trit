//! 递归穷举：按轴依次赋值，走到叶子上比一次。

use crate::prove::PExpr;
use crate::prove::witness::Witness;
use trit_mdd::VAR_COUNT;

/// 一轮网格的账：`failed` 是算不出来的点数，`usable` 是两侧都有定义的点数。
pub(super) struct Grid<'a> {
    pub(super) left: &'a PExpr,
    pub(super) right: &'a PExpr,
    pub(super) point: [i64; VAR_COUNT],
    pub(super) failed: usize,
    pub(super) usable: usize,
}

impl Grid<'_> {
    pub(super) fn walk(&mut self, axes: &[usize], sets: &[Vec<i64>], at: usize) -> Option<Witness> {
        if at == axes.len() {
            return self.leaf();
        }
        sets[at].iter().copied().find_map(|value| {
            self.point[axes[at]] = value;
            self.walk(axes, sets, at + 1)
        })
    }
}
