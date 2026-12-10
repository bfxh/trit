//! 单位传播 + 残基构造：一趟同时做完强制闭包与残基构造，顺手把出现变量压成 1..=m。
//!
//! 从 `dpll.rs` 拆出来只为守住模块预算：那边已顶到台账上限，这里是纯粹的「全表一遍」，
//! 不碰搜索与缓存。

use super::Table;

/// 每个变量的出现表起点（长度 k+2，末位是总长哨兵）。
fn prefix_offsets(lengths: &[u32]) -> Vec<u32> {
    let mut start = vec![0u32; lengths.len() + 1];
    for (index, &amount) in lengths.iter().enumerate() {
        start[index + 1] = start[index] + amount;
    }
    start[..lengths.len()].to_vec()
}

/// 计数器式单位传播 + 残基构造，**一趟**做完（旧写法每个节点要对全表反复扫描：
/// `normalize` 重排全部子句、`propagate` 全表迭代、再全表构造残基）。
///
/// 返回 `(带第 0 段占位的新子句表, 出现变量数, 已赋值变量数)`；出现冲突返回 `None`。
/// 单位传播的强制闭包与顺序无关（合流），所以残基与旧的两段实现逐位相同——
/// 这一点由「节点数 / 分支数 / 组件数 / 缓存命中数全等」的实测对拍钉住，不是口头保证。
pub(super) fn residue(clauses: &Table, k: usize) -> Option<(Table, usize, usize)> {
    // 先做一次「段视图」展平（1 次分配），后面全部按下标访问，
    // 于是这份表内部不再有 `Vec<Vec<..>>` 的每条子句一次分配。
    let open: Vec<&[i32]> = clauses.iter().collect();
    // 出现表用扁平数组 + 前缀偏移（CSR），每节点只 3 次分配，不是 2(k+1) 次小 Vec。
    let mut counts: Vec<u32> = Vec::with_capacity(open.len());
    let mut pos_len = vec![0u32; k + 2];
    let mut neg_len = vec![0u32; k + 2];
    let mut literals = 0usize;
    for &clause in &open {
        counts.push(clause.len() as u32);
        literals += clause.len();
        for &lit in clause {
            let var = lit.unsigned_abs() as usize;
            if lit > 0 {
                pos_len[var] += 1;
            } else {
                neg_len[var] += 1;
            }
        }
    }
    let pos_start = prefix_offsets(&pos_len);
    let neg_start = prefix_offsets(&neg_len);
    let mut pos_at = pos_start.clone();
    let mut neg_at = neg_start.clone();
    let mut occ_pos = vec![0u32; literals];
    let mut occ_neg = vec![0u32; literals];
    for (index, &clause) in open.iter().enumerate() {
        for &lit in clause {
            let var = lit.unsigned_abs() as usize;
            if lit > 0 {
                occ_pos[pos_at[var] as usize] = index as u32;
                pos_at[var] += 1;
            } else {
                occ_neg[neg_at[var] as usize] = index as u32;
                neg_at[var] += 1;
            }
        }
    }

    let mut assign = vec![0i8; k + 1];
    let mut satisfied = vec![false; open.len()];
    let mut trail: Vec<i32> = open
        .iter()
        .filter(|clause| clause.len() == 1)
        .map(|clause| clause[0])
        .collect();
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

    // 第一趟只数长度、标记出现的变量：不再为每条残基子句单独分配 `Vec`。
    let mut occurs = vec![false; k + 1];
    let mut keep: Vec<usize> = Vec::with_capacity(open.len());
    let mut total = 0usize;
    for (index, &clause) in open.iter().enumerate() {
        if satisfied[index] {
            continue;
        }
        if counts[index] == 0 {
            return None;
        }
        let mut kept = 0usize;
        for &lit in clause {
            let var = lit.unsigned_abs() as usize;
            if assign[var] == 0 {
                kept += 1;
                occurs[var] = true;
            }
        }
        debug_assert_eq!(kept, counts[index] as usize, "计数器与实际残基必须一致");
        keep.push(index);
        total += kept;
    }

    // 出现变量压成 1..=m 的新号，然后**边写边换号**。map 随老号单调递增，
    // 所以子句内部的有序性自动保持；整张表的字典序还要靠末尾那次 `sort`。
    // 第 0 段留空给分支插单位子句用（表格因此不用整体挪位）。
    let mut map = vec![0i32; k + 1];
    let mut m = 0usize;
    for var in 1..=k {
        if occurs[var] {
            m += 1;
            map[var] = m as i32;
        }
    }
    let mut numbered = Table {
        lits: Vec::with_capacity(total),
        starts: Vec::with_capacity(keep.len() + 2),
    };
    numbered.starts.push(0);
    numbered.starts.push(0);
    for &index in &keep {
        for &lit in open[index] {
            let var = lit.unsigned_abs() as usize;
            if assign[var] != 0 {
                continue;
            }
            let mapped = map[var];
            debug_assert!(mapped != 0, "残基里的变量必须拿到新号");
            numbered.lits.push(if lit > 0 { mapped } else { -mapped });
        }
        let end = numbered.lits.len() as u32;
        numbered.starts.push(end);
    }
    // 换号之后必须重排：老号→新号对「同一子句内部」是单调的，但整张表的字典序
    // 会被子句首文字的**符号**翻转（实测反例 [3,4,-7] 排在 [-1,-2] 之前），
    // 所以这里不能省。省掉的只有 renumber 的那次全表拷贝。
    numbered.sort();
    Some((numbered, m, assigned))
}
