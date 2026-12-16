//! 每节点复用的临时数组：残基那一趟要十几块短命缓冲，反复 `vec!` 等于每节点付一次
//! malloc/free 的固定成本。
//!
//! 这些缓冲在 `residue` 返回后就没用了，所以挂在 `Counter` 上跨节点复用：搜索同时
//! 只有一条路径在跑，父节点在子节点跑完之前不会再摸它们。

/// `residue` 的临时缓冲。容量只增不减，每次按需 `resize` 并清零。
#[derive(Default)]
pub(super) struct Scratch {
    pub(super) assign: Vec<i8>,
    pub(super) satisfied: Vec<bool>,
    pub(super) trail: Vec<i32>,
    pub(super) occurs: Vec<bool>,
    pub(super) keep: Vec<usize>,
    pub(super) map: Vec<i32>,
    pub(super) counts: Vec<u32>,
    pub(super) pos_start: Vec<u32>,
    pub(super) neg_start: Vec<u32>,
    pub(super) occ_pos: Vec<u32>,
    pub(super) occ_neg: Vec<u32>,
    pub(super) order: Vec<usize>,
    pub(super) sort_lits: Vec<i32>,
    pub(super) sort_starts: Vec<u32>,
    pos_at: Vec<u32>,
    neg_at: Vec<u32>,
}

impl Scratch {
    /// 把 `buffer` 调整成 `len` 个默认值：容量够时只覆盖写，不重新分配。
    pub(super) fn reset<T: Copy + Default>(buffer: &mut Vec<T>, len: usize) {
        buffer.clear();
        buffer.resize(len, T::default());
    }

    /// 建出现表（CSR）：一趟数长度 + 前缀和 + 一趟填下标，全部写进复用缓冲。
    ///
    /// 布局与旧版逐位相同——`counts` 是每条子句的字面量数（传播时当计数器用），
    /// `pos_start` / `neg_start` 是每个变量在 `occ_pos` / `occ_neg` 里的起点。
    pub(super) fn occurrence(&mut self, open: &[&[i32]], k: usize) {
        Self::reset(&mut self.counts, open.len());
        Self::reset(&mut self.pos_start, k + 2);
        Self::reset(&mut self.neg_start, k + 2);
        let mut literals = 0usize;
        for (index, &clause) in open.iter().enumerate() {
            self.counts[index] = clause.len() as u32;
            literals += clause.len();
            for &lit in clause {
                let var = lit.unsigned_abs() as usize;
                if lit > 0 {
                    self.pos_start[var] += 1;
                } else {
                    self.neg_start[var] += 1;
                }
            }
        }
        // 长度就地变成前缀和；`*_at` 另存一份游标，填完即废。
        for (start, at) in [
            (&mut self.pos_start, &mut self.pos_at),
            (&mut self.neg_start, &mut self.neg_at),
        ] {
            let mut running = 0u32;
            for slot in start.iter_mut() {
                let amount = *slot;
                *slot = running;
                running += amount;
            }
            at.clear();
            at.extend_from_slice(start);
        }
        Self::reset(&mut self.occ_pos, literals);
        Self::reset(&mut self.occ_neg, literals);
        for (index, &clause) in open.iter().enumerate() {
            for &lit in clause {
                let var = lit.unsigned_abs() as usize;
                if lit > 0 {
                    let at = &mut self.pos_at[var];
                    self.occ_pos[*at as usize] = index as u32;
                    *at += 1;
                } else {
                    let at = &mut self.neg_at[var];
                    self.occ_neg[*at as usize] = index as u32;
                    *at += 1;
                }
            }
        }
    }
}
