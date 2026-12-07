//! 赋值点的两阶段扫描：先宽后深。
//!
//! 宽扫给**所有出现的变量**试 `{0, 1, -1}`，八变量也就 `3^8 = 6561` 次求值；深扫只给
//! 前四个变量加上 `{2, -2, 3}`，补的是「值太小够不到」的反例。两阶段不重叠：宽扫管
//! 「变量多、值小」，深扫管「变量少、值大」。

use super::{PExpr, POINTS, VAR_COUNT, Witness, eval};

/// 宽扫的值域：够小，才能把所有变量都放进来。
const WIDE: [i64; 3] = [0, 1, -1];

/// 宽扫最多覆盖的变量数，`3^8 = 6561`；再多一层就上万。
const WIDE_MAX_AXES: usize = 8;

/// 深扫只给前四个变量更大的值，`6^4 = 1296`。
const DEEP_MAX_AXES: usize = 4;

/// 穷举赋值点：先宽后深，找到第一个两侧不等的点就返回。
pub(in crate::prove) fn search(left: &PExpr, right: &PExpr) -> Option<Witness> {
    let mut used = [false; VAR_COUNT];
    left.collect_vars(&mut used);
    right.collect_vars(&mut used);
    let all: Vec<usize> = (0..VAR_COUNT).filter(|&axis| used[axis]).collect();
    let mut point = [0i64; VAR_COUNT];
    let wide = &all[..all.len().min(WIDE_MAX_AXES)];
    if let Some(found) = walk(wide, &WIDE, 0, &mut point, left, right) {
        return Some(found);
    }
    let deep = &all[..all.len().min(DEEP_MAX_AXES)];
    walk(deep, &POINTS, 0, &mut point, left, right)
}

fn walk(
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

#[cfg(test)]
mod tests;
