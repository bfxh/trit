//! 真值表 → 规范 MDD 的底向上构造（[`Mdd::from_truth_table`]）。
//!
//! 真值表按 [`trit_eval::assignment_index`] 编号（`False = 0`、`True = 1`、
//! `Unknown = 2`，第一个变量是 3 进制最低位），与层内 `digit` 的槽位顺序
//! （`False = 0`、`Unknown = 1`、`True = 2`）不同；构造时先换成层内混合进制
//! 编号，再从最深层往上合并，每层调用 `Mdd::mk` 共享同构子树。

use trit_core::value::Ternary;

use crate::mdd::{Mdd, MddError, NodeId, TERM_FALSE};

impl Mdd {
    /// 由完整真值表构造规范 MDD，返回根编号。
    ///
    /// `values` 按 [`trit_eval::assignment_index`] 编号：`False = 0`、`True = 1`、
    /// `Unknown = 2`，`self.packing().vars()[0]` 是最低位；长度必须等于 `3^n`。
    /// 只支持全三值打包（含二值位时返回 [`MddError::Malformed`]）。
    pub fn from_truth_table(&mut self, values: &[Ternary]) -> Result<NodeId, MddError> {
        let n = self.packing().var_count();
        let levels = self.packing().level_count();
        let mut radices = Vec::with_capacity(levels);
        for level in 0..levels {
            let (lo, hi) = self.packing().span(level)?;
            let radix = self.packing().radix(level)?;
            if radix != 3u32.pow((hi - lo) as u32) {
                return Err(MddError::Malformed("真值表构造只支持全三值打包"));
            }
            radices.push(radix as usize);
        }
        let expected = 3usize
            .checked_pow(u32::try_from(n).map_err(|_| MddError::Malformed("变量数溢出"))?)
            .ok_or(MddError::Malformed("真值表长度溢出"))?;
        if values.len() != expected {
            return Err(MddError::Malformed("真值表长度与 3^n 不一致"));
        }
        let pow3: Vec<usize> = (0..=n).map(|i| 3usize.pow(i as u32)).collect();
        let mut table: Vec<NodeId> = vec![TERM_FALSE; expected];
        for (index, &value) in values.iter().enumerate() {
            let mut pos = 0usize;
            for (level, &radix) in radices.iter().enumerate() {
                let (lo, hi) = self.packing().span(level)?;
                let mut digit = 0usize;
                let mut weight = 1usize;
                for &p3 in pow3.iter().take(hi).skip(lo) {
                    let d = (index / p3) % 3;
                    // assignment_index: False=0, True=1, Unknown=2
                    // 槽位顺序:        False=0, Unknown=1, True=2
                    let slot = match d {
                        0 => 0,
                        1 => 2,
                        _ => 1,
                    };
                    digit += slot * weight;
                    weight *= 3;
                }
                pos = pos * radix + digit;
            }
            table[pos] = Self::terminal(value);
        }
        let mut cur = table;
        for level in (0..levels).rev() {
            let radix = radices[level];
            let mut next = Vec::with_capacity(cur.len() / radix);
            for chunk in cur.chunks_exact(radix) {
                next.push(self.mk(level as u32, chunk.to_vec())?);
            }
            cur = next;
        }
        Ok(cur[0])
    }
}
