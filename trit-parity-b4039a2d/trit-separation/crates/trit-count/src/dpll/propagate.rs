//! 单位传播：计数器 + CSR 出现表，一趟算出强制闭包。
//!
//! 与残基构造分开只为守住模块预算；两段都不碰搜索与缓存。传播在 `scratch` 上就地做，
//! 返回后 `assign` / `satisfied` / `counts` 就是传播结果，残基构造直接接着读。

use super::scratch::Scratch;

/// 计数器式单位传播；出现冲突返回 `None`，否则返回已赋值的变量数。
///
/// 强制闭包与赋值顺序无关（合流），所以结果与旧的两段实现逐位相同——
/// 由「节点数 / 分支数 / 组件数 / 缓存命中数全等」的实测对拍钉住，不是口头保证。
pub(super) fn propagate(open: &[&[i32]], k: usize, scratch: &mut Scratch) -> Option<usize> {
    Scratch::reset(&mut scratch.assign, k + 1);
    Scratch::reset(&mut scratch.satisfied, open.len());
    Scratch::reset(&mut scratch.trail, 0);
    for clause in open {
        if clause.len() == 1 {
            scratch.trail.push(clause[0]);
        }
    }
    let Scratch {
        assign,
        satisfied,
        trail,
        counts,
        pos_start,
        neg_start,
        occ_pos,
        occ_neg,
        ..
    } = scratch;
    let mut assigned = 0usize;
    let mut head = 0;
    while head < trail.len() {
        let lit = trail[head];
        head += 1;
        let var = lit.unsigned_abs() as usize;
        let value = if lit > 0 { 1 } else { -1 };
        if assign[var] == value {
            continue;
        }
        if assign[var] != 0 {
            return None;
        }
        assign[var] = value;
        assigned += 1;
        let (fill_from, fill_to, starve_from, starve_to) = if value == 1 {
            (
                pos_start[var],
                pos_start[var + 1],
                neg_start[var],
                neg_start[var + 1],
            )
        } else {
            (
                neg_start[var],
                neg_start[var + 1],
                pos_start[var],
                pos_start[var + 1],
            )
        };
        let (fills, starves) = if value == 1 {
            (
                &occ_pos[fill_from as usize..fill_to as usize],
                &occ_neg[starve_from as usize..starve_to as usize],
            )
        } else {
            (
                &occ_neg[fill_from as usize..fill_to as usize],
                &occ_pos[starve_from as usize..starve_to as usize],
            )
        };
        for &clause in fills {
            satisfied[clause as usize] = true;
        }
        for &clause in starves {
            // 已满足的子句不再参与计数：它的文字还会出现在出现表里，
            // 不跳过的话会被扣到 0 ⇒ 假冲突（第一版就是这么被 13 条测试当场抓住的）。
            if satisfied[clause as usize] {
                continue;
            }
            let slot = &mut counts[clause as usize];
            if *slot <= 1 {
                return None;
            }
            *slot -= 1;
            if *slot == 1 {
                let remaining = open[clause as usize]
                    .iter()
                    .copied()
                    .find(|&lit| assign[lit.unsigned_abs() as usize] == 0)?;
                trail.push(remaining);
            }
        }
    }
    Some(assigned)
}
