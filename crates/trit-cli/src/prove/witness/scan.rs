//! 赋值点的两阶段扫描：先宽后深。
//!
//! 宽扫给**所有出现的变量**试 `{0, 1, -1}`，八变量也就 `3^8 = 6561` 次求值；深扫默认只给
//! 前四个变量加上 `{2, -2, 3}`，补的是「值太小够不到」的反例。`deep` 打开时深扫覆盖所有
//! 变量，代价是 `6^k`——八变量最坏约 0.7 秒，所以只作显式开关。

mod walk;

use super::{PExpr, POINTS, VAR_COUNT, Witness};
use walk::walk;

/// 宽扫的值域：够小，才能把所有变量都放进来。
const WIDE: [i64; 3] = [0, 1, -1];

/// 宽扫最多覆盖的变量数，`3^8 = 6561`；再多一层就上万。
const WIDE_MAX_AXES: usize = 8;

/// 深扫默认只给前四个变量更大的值，`6^4 = 1296`。
const DEEP_MAX_AXES: usize = 4;

/// 穷举赋值点：先宽扫，再按 `deep` 决定深扫铺多宽。
pub(in crate::prove) fn search(left: &PExpr, right: &PExpr, deep: bool) -> Option<Witness> {
    let mut used = [false; VAR_COUNT];
    left.collect_vars(&mut used);
    right.collect_vars(&mut used);
    let all: Vec<usize> = (0..VAR_COUNT).filter(|&axis| used[axis]).collect();
    let mut point = [0i64; VAR_COUNT];
    let wide = &all[..all.len().min(WIDE_MAX_AXES)];
    if let Some(found) = walk(wide, &WIDE, 0, &mut point, left, right) {
        return Some(found);
    }
    let near = if deep {
        &all[..]
    } else {
        &all[..all.len().min(DEEP_MAX_AXES)]
    };
    walk(near, &POINTS, 0, &mut point, left, right)
}

#[cfg(test)]
mod tests;
