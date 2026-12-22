//! 重复目标去重：合法层内用按层延迟分配的位图，层外/越界坐标退回稀疏集合。
//!
//! 旧实现用 `BTreeMap` 为每个写入坐标保存一个节点，合法的大 tile 会按
//! `rows × cols` 放大成千万级堆分配；位图只占层面积 / 8 字节，且按需分配。

use std::collections::{HashMap, HashSet};

use crate::net::Net;

pub(super) struct Seen {
    dense: HashMap<usize, LayerSeen>,
    sparse: HashSet<(usize, u8, usize, usize)>,
}

struct LayerSeen {
    cols: usize,
    trit: Vec<u64>,
    bias: Vec<u64>,
    scale: Vec<u64>,
}

impl LayerSeen {
    fn new(rows: usize, cols: usize) -> Self {
        Self {
            cols,
            trit: vec![0; (rows * cols).div_ceil(64)],
            bias: vec![0; rows.div_ceil(64)],
            scale: vec![0; rows.div_ceil(64)],
        }
    }
}

impl Seen {
    pub(super) fn new() -> Self {
        Self {
            dense: HashMap::new(),
            sparse: HashSet::new(),
        }
    }

    /// 标记目标键；返回 `true` 表示它此前已经出现过。
    pub(super) fn mark(
        &mut self,
        net: &Net,
        (layer, kind, row, col): (usize, u8, usize, usize),
    ) -> bool {
        let Some(one) = net.layer(layer) else {
            return !self.sparse.insert((layer, kind, row, col));
        };
        let (rows, cols) = (one.rows(), one.cols());
        let in_range = match kind {
            0 => row < rows && col < cols,
            1 | 2 => row < rows,
            _ => false,
        };
        if !in_range {
            return !self.sparse.insert((layer, kind, row, col));
        }
        let seen = self
            .dense
            .entry(layer)
            .or_insert_with(|| LayerSeen::new(rows, cols));
        let (bits, index) = match kind {
            0 => (&mut seen.trit, row * seen.cols + col),
            1 => (&mut seen.bias, row),
            _ => (&mut seen.scale, row),
        };
        let (word, mask) = (index / 64, 1u64 << (index % 64));
        if bits[word] & mask != 0 {
            return true;
        }
        bits[word] |= mask;
        false
    }
}
