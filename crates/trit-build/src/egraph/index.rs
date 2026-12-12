//! e-matching 头索引：按规则左式的根算子筛候选 e-class。
//!
//! 重写每轮对每条规则都要找 lhs，旧实现从所有 e-class 扫起、每个 class 再扫 e-node。
//! 这里只维护「哪些根 class 含 Not / 哪个二元算子」的倒排，匹配入口仍走同一套
//! `match_pattern`，因此语义不变；索引只负责少扫无关 class。

use super::*;

/// 小图全扫描比维护/查询头掩码更便宜；超过这个规模才启用过滤。
pub(super) const MIN_CLASSES: usize = 512;

#[derive(Default)]
pub(super) struct EmatchIndex {
    not: Vec<ClassId>,
    bins: [Vec<ClassId>; 5],
    /// 每个 class 的头算子位图：bit0=Not，bit(1+op)=二元算子。
    heads: Vec<u8>,
}

impl EmatchIndex {
    pub(super) fn add(&mut self, class: ClassId, kind: &Kind) {
        self.ensure_head(class);
        match kind {
            Kind::Not(_) => {
                self.not.push(class);
                self.heads[class] |= 1;
            }
            Kind::Bin(op, _, _) => {
                self.bins[*op as usize].push(class);
                self.heads[class] |= head_bit(*op);
            }
            Kind::Var(_) | Kind::Const(_) => {}
        }
    }

    /// 两个 class 合并后，把被并掉 class 的索引项提升到保留 class。
    pub(super) fn promote(&mut self, keep: ClassId, drop: ClassId) {
        self.ensure_head(keep);
        let drop_mask = self.heads.get(drop).copied().unwrap_or(0);
        if drop_mask & 1 != 0 {
            self.not.push(keep);
        }
        for (op, bin) in self.bins.iter_mut().enumerate() {
            if drop_mask & (1 << (op + 1)) != 0 {
                bin.push(keep);
            }
        }
        self.heads[keep] |= drop_mask;
    }

    pub(super) fn rebuild(&mut self, classes: &[Vec<Kind>], roots: Vec<ClassId>) {
        self.not.clear();
        for list in &mut self.bins {
            list.clear();
        }
        self.heads.clear();
        self.heads.resize(classes.len(), 0);
        for class in roots {
            let mut has_not = false;
            let mut has_bin = [false; 5];
            for kind in &classes[class] {
                match kind {
                    Kind::Not(_) => has_not = true,
                    Kind::Bin(op, _, _) => has_bin[*op as usize] = true,
                    Kind::Var(_) | Kind::Const(_) => {}
                }
            }
            if has_not {
                self.not.push(class);
                self.heads[class] |= 1;
            }
            for (op, present) in has_bin.iter().enumerate() {
                if *present {
                    self.bins[op].push(class);
                    self.heads[class] |= 1 << (op + 1);
                }
            }
        }
    }

    /// 该 root class 是否可能匹配某个规则左式的头算子；变量/常量头总是 true。
    pub(super) fn allows(&self, class: ClassId, pat: &Pat) -> bool {
        let mask = self.heads.get(class).copied().unwrap_or(0);
        match pat {
            Pat::Not(_) => mask & 1 != 0,
            Pat::Bin(op, _, _) => mask & head_bit(*op) != 0,
            Pat::Var(_) | Pat::Const(_) => true,
        }
    }

    fn ensure_head(&mut self, class: ClassId) {
        if self.heads.len() <= class {
            self.heads.resize(class + 1, 0);
        }
    }

    #[cfg(test)]
    pub(super) fn not(&self) -> &[ClassId] {
        &self.not
    }

    #[cfg(test)]
    pub(super) fn bin(&self, op: Op) -> &[ClassId] {
        &self.bins[op as usize]
    }
}

fn head_bit(op: Op) -> u8 {
    1 << (op as usize + 1)
}
