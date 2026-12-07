//! 老两轮采样：先宽扫，再按 `deep` 决定深扫铺多宽。流水线第一站只用它取反例。

use crate::prove::PExpr;
use crate::prove::witness::{POINTS, Witness};
use trit_mdd::VAR_COUNT;

use super::super::walk::Grid;

/// 宽扫的值域：够小，才能把所有变量都放进来。
const WIDE: [i64; 3] = [0, 1, -1];

/// 宽扫最多覆盖的变量数，`3^8 = 6561`；再多一层就上万。
const WIDE_MAX_AXES: usize = 8;

/// 深扫默认只给前四个变量更大的值，`6^4 = 1296`。
const DEEP_MAX_AXES: usize = 4;

pub(in crate::prove) fn search(left: &PExpr, right: &PExpr, deep: bool) -> Option<Witness> {
    let mut used = [false; VAR_COUNT];
    left.collect_vars(&mut used);
    right.collect_vars(&mut used);
    let all: Vec<usize> = (0..VAR_COUNT).filter(|&axis| used[axis]).collect();
    let mut grid = Grid {
        left,
        right,
        point: [0i64; VAR_COUNT],
        failed: 0,
    };
    let wide = &all[..all.len().min(WIDE_MAX_AXES)];
    let picks = vec![&WIDE[..]; wide.len()];
    if let Some(found) = grid.walk(wide, &picks, 0) {
        return Some(found);
    }
    let near = if deep {
        &all[..]
    } else {
        &all[..all.len().min(DEEP_MAX_AXES)]
    };
    let picks = vec![&POINTS[..]; near.len()];
    grid.walk(near, &picks, 0)
}
