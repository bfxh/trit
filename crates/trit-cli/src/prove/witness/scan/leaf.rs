//! 叶子上的一次比较：交叉相乘定相等，算不出来就记账。

use crate::prove::witness::{Witness, eval};

use super::walk::Grid;

impl Grid<'_> {
    /// 判一个点：`Some` 就是反例。两侧都无定义或交叉相乘溢出的点只记账，不当反例。
    pub(super) fn leaf(&mut self) -> Option<Witness> {
        let (Some(a), Some(b)) = (eval(self.left, &self.point), eval(self.right, &self.point))
        else {
            self.failed += 1;
            return None;
        };
        let defined = a.den != 0 && b.den != 0;
        self.usable += usize::from(defined);
        match a.same(&b) {
            Some(true) => None,
            Some(false) if defined => Some(Witness::at(self.point, a, b)),
            _ => {
                self.failed += 1;
                None
            }
        }
    }
}
