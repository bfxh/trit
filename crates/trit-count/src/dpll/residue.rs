//! 残基构造：把传播结果写成一张带占位段的新子句表，顺手把出现变量压成 1..=m。
//!
//! 从 `dpll.rs` 拆出来只为守住模块预算：那边已顶到台账上限，这里只做「全表一遍」，
//! 不碰搜索与缓存。临时数组全部从 `Scratch` 借，不再每节点重新分配。

use super::Table;
use super::components::union;
use super::propagate::propagate;
use super::scratch::Scratch;

/// 单位传播 + 残基构造的总入口。
///
/// 返回 `(带第 0 段占位的新子句表, 出现变量数, 已赋值变量数, 连通块并查集)`；出现冲突返回 `None`。
/// 传播走 [`propagate`]，这里只接它的结果：子句表进入时已是规范形（`count_cnf` 整理一次，
/// 分支用 `insert_unit` 插回有序位置），所以这一步不再重排全表。
pub(super) fn residue(
    clauses: &Table,
    k: usize,
    scratch: &mut Scratch,
) -> Option<(Table, usize, usize, Vec<usize>)> {
    // 段视图摊平（借父表），后面全部按下标访问，不再为每条子句单独分配。
    let open: Vec<&[i32]> = clauses.iter().collect();
    // 出现表用扁平数组 + 前缀偏移（CSR），整份写进复用缓冲，不再每节点 9 次分配。
    scratch.occurrence(&open, k);
    let assigned = propagate(&open, k, scratch)?;

    // 第一趟只数长度、标记出现的变量：不再为每条残基子句单独分配 `Vec`。
    Scratch::reset(&mut scratch.occurs, k + 1);
    Scratch::reset(&mut scratch.keep, 0);
    let mut total = 0usize;
    for (index, &clause) in open.iter().enumerate() {
        if scratch.satisfied[index] {
            continue;
        }
        if scratch.counts[index] == 0 {
            return None;
        }
        let mut kept = 0usize;
        for &lit in clause {
            let var = lit.unsigned_abs() as usize;
            if scratch.assign[var] == 0 {
                kept += 1;
                scratch.occurs[var] = true;
            }
        }
        debug_assert_eq!(
            kept, scratch.counts[index] as usize,
            "计数器与实际残基必须一致"
        );
        scratch.keep.push(index);
        total += kept;
    }

    // 出现变量压成 1..=m 的新号，然后**边写边换号**。map 随老号单调递增，
    // 所以子句内部的有序性自动保持；整张表的字典序还要靠末尾那次 `sort`。
    // 第 0 段留空给分支插单位子句用（表格因此不用整体挪位）。
    Scratch::reset(&mut scratch.map, k + 1);
    let mut m = 0usize;
    for var in 1..=k {
        if scratch.occurs[var] {
            m += 1;
            scratch.map[var] = m as i32;
        }
    }
    let mut numbered = Table {
        lits: Vec::with_capacity(total),
        starts: Vec::with_capacity(scratch.keep.len() + 2),
    };
    numbered.starts.push(0);
    numbered.starts.push(0);
    let mut parent: Vec<usize> = (0..=m).collect();
    for &index in &scratch.keep {
        let mut anchor = 0usize;
        for &lit in open[index] {
            let var = lit.unsigned_abs() as usize;
            if scratch.assign[var] != 0 {
                continue;
            }
            let mapped = scratch.map[var];
            debug_assert!(mapped != 0, "残基里的变量必须拿到新号");
            numbered.lits.push(if lit > 0 { mapped } else { -mapped });
            if anchor == 0 {
                anchor = mapped as usize;
            } else {
                // 连通块并查集在这里顺手做掉：这一趟本来就要摸每个残基文字，
                // `decompose` 于是不必再为「哪些变量连通」单走一遍全表。
                union(&mut parent, anchor, mapped as usize);
            }
        }
        let end = numbered.lits.len() as u32;
        numbered.starts.push(end);
    }
    // 换号之后必须重排：老号→新号对「同一子句内部」是单调的，但整张表的字典序
    // 会被子句首文字的**符号**翻转（实测反例 [3,4,-7] 排在 [-1,-2] 之前），
    // 所以这里不能省。省掉的只有 renumber 的那次全表拷贝。
    super::order::canonicalize(&mut numbered, scratch);
    Some((numbered, m, assigned, parent))
}
