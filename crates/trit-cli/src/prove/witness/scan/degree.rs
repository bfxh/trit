//! 每个变量的次数上界：完备网格的边长由它定。
//!
//! 只沿表达式树累加（`x*x` 次数相加、`(x+y)^3` 乘以 3），不展开，所以是**上界**。估松了
//! 只是网格大一点，判得照样对；估小了会把网格切短，那才会把不等判成相等。

use crate::prove::PExpr;
use trit_mdd::VAR_COUNT;

use super::cross;

pub(super) type Degs = [u32; VAR_COUNT];

/// 两侧交叉相乘 `num_l * den_r - num_r * den_l` 后的逐变量次数上界。含除法也照样有界。
pub(in crate::prove) fn bounds(left: &PExpr, right: &PExpr) -> Option<Degs> {
    let ((ln, ld), (rn, rd)) = (cross::pair(left)?, cross::pair(right)?);
    Some(cross::over(ln, rd, rn, ld))
}

#[cfg(test)]
#[path = "ratio_tests.rs"]
mod tests;
