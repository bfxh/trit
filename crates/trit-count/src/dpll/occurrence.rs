//! 出现表（CSR）：把「变量 → 出现在哪些子句里」压成两段扁平下标流。
//!
//! 从 `dpll/residue.rs` 拆出来只为守住模块预算（那边已顶到台账上限）：这里只建表，
//! 不碰传播与残基。

/// 每个变量的出现表起点（长度 k+2，末位是总长哨兵）。
fn prefix_offsets(lengths: &[u32]) -> Vec<u32> {
    let mut start = vec![0u32; lengths.len() + 1];
    for (index, &amount) in lengths.iter().enumerate() {
        start[index + 1] = start[index] + amount;
    }
    start[..lengths.len()].to_vec()
}

/// `build` 的产出：`(counts, pos_start, neg_start, occ_pos, occ_neg)`。
pub(super) type Occurrence = (Vec<u32>, Vec<u32>, Vec<u32>, Vec<u32>, Vec<u32>);

/// 一次摸完字面量与出现表；`counts` 是每条子句的字面量数，传播时当计数器用。
pub(super) fn build(open: &[&[i32]], k: usize) -> Occurrence {
    let mut counts: Vec<u32> = Vec::with_capacity(open.len());
    let mut pos_len = vec![0u32; k + 2];
    let mut neg_len = vec![0u32; k + 2];
    let mut literals = 0usize;
    for &clause in open {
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

    (counts, pos_start, neg_start, occ_pos, occ_neg)
}
