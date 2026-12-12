//! 取值列：按次数现铺 `d + 1` 个互异整数，幅值尽量小——值小才不易溢出。

use super::degree::Degs;

/// 前 `len` 个取值：`0, 1, -1, 2, -2, …`，第 `i` 个的幅值是 `⌈i/2⌉`。
/// 写死一列 21 个值只能管到 20 次，超了就整条放弃完备网格——那才是真正的天花板。
pub(super) fn column(len: usize) -> Vec<i64> {
    (0..len)
        .map(|index| {
            let half = (index / 2) as i64;
            if index % 2 == 1 { half + 1 } else { -half }
        })
        .collect()
}

/// 网格点数 `Π(d_i + 1)`；超出预算就返回 `None`——那一档只能抽样。
pub(in crate::prove) fn plan(degs: &Degs, budget: usize) -> Option<usize> {
    let mut points: usize = 1;
    for &degree in degs {
        let need = usize::try_from(degree).ok()?.checked_add(1)?;
        points = points.checked_mul(need).filter(|&n| n <= budget)?;
    }
    Some(points)
}

#[cfg(test)]
#[path = "spine_tests.rs"]
mod tests;
