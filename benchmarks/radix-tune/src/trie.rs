//! 固定扇出前缀 trie（32 位键，每层取 `k` bit，子槽位 `2^k` 个）。

/// 预先算好的建树计划；`slots` 按唯一键的层占用上界一次分配，避免计时里反复扩容。
#[derive(Clone, Debug)]
pub struct Plan {
    pub radix: usize,
    pub depth: usize,
    pub shifts: Vec<(u32, u32)>,
    pub max_nodes: usize,
    pub slots: usize,
}

/// 估算给定 `n` 个键、每层 `k` bit 的最坏节点数与槽位占用。
pub fn plan(n: usize, k: u32) -> Plan {
    let radix = 1usize << k;
    let rem = 32 % k;
    let mut shifts = Vec::new();
    let mut consumed = 0u32;
    if rem > 0 {
        shifts.push((32 - rem, rem));
        consumed = rem;
    }
    while consumed < 32 {
        consumed += k;
        shifts.push((32 - consumed, k));
    }
    let mut total = 1usize;
    let mut cap = 1usize;
    for _ in 0..shifts.len() {
        cap = cap.saturating_mul(radix).min(n.max(1));
        total = total.saturating_add(cap);
    }
    Plan {
        radix,
        depth: shifts.len(),
        shifts,
        max_nodes: total,
        slots: (total + 1).saturating_mul(radix),
    }
}

pub struct Trie {
    plan: Plan,
    nodes: Vec<u32>,
}

impl Trie {
    /// 按计划预留上界槽位并建空树（1 号槽为根，0 号槽恒为空指针）。
    pub fn new(plan: Plan) -> Self {
        let mut nodes = Vec::with_capacity(plan.slots);
        nodes.resize(plan.radix * 2, 0);
        Self { nodes, plan }
    }

    /// 插入一个 32 位键；已存在时只走到叶，不新建节点。
    pub fn insert(&mut self, key: u32) {
        let radix = self.plan.radix;
        let mut node = 1usize;
        for level in 0..self.plan.depth {
            let (shift, width) = self.plan.shifts[level];
            let digit = ((key >> shift) & ((1u32 << width) - 1)) as usize;
            let slot = node * radix + digit;
            let mut next = self.nodes[slot] as usize;
            if next == 0 {
                next = self.nodes.len() / radix;
                self.nodes.resize(self.nodes.len() + radix, 0);
                self.nodes[slot] = next as u32;
            }
            node = next;
        }
    }

    /// 查询键是否存在（键均为定长 32 位，走到叶即存在）。
    pub fn contains(&self, key: u32) -> bool {
        let radix = self.plan.radix;
        let mut node = 1usize;
        for level in 0..self.plan.depth {
            let (shift, width) = self.plan.shifts[level];
            let digit = ((key >> shift) & ((1u32 << width) - 1)) as usize;
            let next = self.nodes[node * radix + digit] as usize;
            if next == 0 {
                return false;
            }
            node = next;
        }
        true
    }

    /// 实际占用节点数（含根，不含 0 号空槽）。
    pub fn node_count(&self) -> usize {
        self.nodes.len() / self.plan.radix - 1
    }

    /// 实际节点池字节数（含 0 号空槽，不含 `Vec` 预留容量与分配器头）。
    pub fn bytes(&self) -> usize {
        self.nodes.len() * 4
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn mix(mut x: u32) -> u32 {
        x ^= x >> 16;
        x = x.wrapping_mul(0x7feb_352d);
        x ^= x >> 15;
        x = x.wrapping_mul(0x846c_a68b);
        x ^ (x >> 16)
    }

    #[test]
    fn non_divisor_widths_find_all_keys_and_reject_missing() {
        for k in 1..=8u32 {
            let n = 500usize;
            let plan = plan(n, k);
            assert_eq!(plan.depth, (32usize).div_ceil(k as usize), "k={k}");
            let mut trie = Trie::new(plan.clone());
            let keys: Vec<u32> = (0..n * 2).map(|i| mix(i as u32)).collect();
            for &key in &keys[..n] {
                trie.insert(key);
            }
            assert!(trie.node_count() <= plan.max_nodes, "k={k}");
            for &key in &keys[..n] {
                assert!(trie.contains(key), "k={k} key={key:#x}");
            }
            let misses = keys[n..].iter().filter(|&&key| trie.contains(key)).count();
            assert_eq!(misses, 0);
            assert_eq!(trie.bytes(), (trie.node_count() + 1) * plan.radix * 4);
        }
    }

    #[test]
    fn duplicate_inserts_do_not_grow_the_tree() {
        let mut trie = Trie::new(plan(16, 4));
        for key in [7u32; 8] {
            trie.insert(key);
        }
        let once = trie.node_count();
        for key in [7u32; 8] {
            trie.insert(key);
        }
        assert_eq!(trie.node_count(), once);
        assert!(trie.contains(7));
        assert!(!trie.contains(8));
    }
}
