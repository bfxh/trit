//! 递归穷举：按轴依次赋值，走到叶子上求值比较。

use crate::prove::PExpr;
use crate::prove::witness::{Witness, eval};
use trit_mdd::VAR_COUNT;

/// 一轮网格的账：`failed` 是求值失败（溢出、除零、除不尽）的点数，非零就不算穷举完。
pub(super) struct Grid<'a> {
    pub(super) left: &'a PExpr,
    pub(super) right: &'a PExpr,
    pub(super) point: [i64; VAR_COUNT],
    pub(super) failed: usize,
}

impl Grid<'_> {
    pub(super) fn walk(&mut self, axes: &[usize], sets: &[&[i64]], at: usize) -> Option<Witness> {
        if at == axes.len() {
            return match (eval(self.left, &self.point), eval(self.right, &self.point)) {
                (Some(lhs), Some(rhs)) if lhs != rhs => Some(Witness::at(self.point, lhs, rhs)),
                (Some(_), Some(_)) => None,
                _ => {
                    self.failed += 1;
                    None
                }
            };
        }
        sets[at].iter().copied().find_map(|value| {
            self.point[axes[at]] = value;
            self.walk(axes, sets, at + 1)
        })
    }
}
