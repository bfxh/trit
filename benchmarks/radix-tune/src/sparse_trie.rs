//! 稀疏 / 路径压缩 trie 的两个对照实现（32 位键，无删除）：
//!
//! - `ArtTrie`：4-bit nibble 的自适应 radix tree（Node4 / Node16）+ 路径压缩，
//!   节点池按类型分开存放（叶子 4 B、Node4 28 B、Node16 72 B）；
//! - `PatriciaTrie`：二进制 crit-bit（path-compressed binary trie），每个内部节点
//!   记一个关键 bit，叶子存完整 32 位键（叶子 4 B、分支 12 B）。
//!
//! 两者都只服务基准：计数实际使用的池长度（不含 Vec 预留容量与分配器头）。

const NONE: u32 = u32::MAX;
const KIND_MASK: u32 = 0xc000_0000;
const IDX_MASK: u32 = 0x3fff_ffff;
const KIND_LEAF: u32 = 0x0000_0000;
const KIND_N4: u32 = 0x4000_0000;
const KIND_N16: u32 = 0x8000_0000;

fn nibble(key: u32, pos: usize) -> u8 {
    debug_assert!(pos < 8);
    ((key >> (28 - 4 * pos)) & 0xf) as u8
}

fn pack_nibbles(key: u32, start: usize, count: usize) -> u32 {
    let mut out = 0u32;
    for i in 0..count {
        out = (out << 4) | nibble(key, start + i) as u32;
    }
    out
}

fn prefix_nibble(prefix: u32, plen: usize, index: usize) -> u8 {
    ((prefix >> (4 * (plen - 1 - index))) & 0xf) as u8
}

fn common_prefix_key_prefix(key: u32, depth: usize, prefix: u32, plen: usize) -> usize {
    for i in 0..plen {
        if nibble(key, depth + i) != prefix_nibble(prefix, plen, i) {
            return i;
        }
    }
    plen
}

fn common_prefix_keys(a: u32, b: u32, depth: usize) -> usize {
    let mut count = 0usize;
    while depth + count < 8 && nibble(a, depth + count) == nibble(b, depth + count) {
        count += 1;
    }
    count
}

#[derive(Clone, Copy)]
struct Node4 {
    prefix: u32,
    prefix_len: u8,
    len: u8,
    keys: [u8; 4],
    children: [u32; 4],
}

impl Node4 {
    fn new(prefix: u32, prefix_len: u8) -> Self {
        Self {
            prefix,
            prefix_len,
            len: 0,
            keys: [0; 4],
            children: [NONE; 4],
        }
    }

    fn find(&self, key: u8) -> Option<usize> {
        self.keys[..self.len as usize]
            .iter()
            .position(|&candidate| candidate == key)
    }

    fn add_child(&mut self, key: u8, child: u32) -> bool {
        if self.len >= 4 {
            return false;
        }
        let index = self.len as usize;
        self.keys[index] = key;
        self.children[index] = child;
        self.len += 1;
        true
    }
}

#[derive(Clone, Copy)]
struct Node16 {
    prefix: u32,
    prefix_len: u8,
    children: [u32; 16],
}

impl Node16 {
    fn new(prefix: u32, prefix_len: u8) -> Self {
        Self {
            prefix,
            prefix_len,
            children: [NONE; 16],
        }
    }
}

/// ART（nibble=4 bit，Node4/Node16，带路径压缩）。
pub struct ArtTrie {
    root: Option<u32>,
    leaves: Vec<u32>,
    n4s: Vec<Node4>,
    n16s: Vec<Node16>,
}

impl ArtTrie {
    pub fn new() -> Self {
        Self {
            root: None,
            leaves: Vec::new(),
            n4s: Vec::new(),
            n16s: Vec::new(),
        }
    }

    fn alloc_leaf(&mut self, key: u32) -> u32 {
        let index = self.leaves.len() as u32;
        assert!(index <= IDX_MASK, "ART 叶子数超过句柄上限");
        self.leaves.push(key);
        KIND_LEAF | index
    }

    fn alloc_n4(&mut self, node: Node4) -> u32 {
        let index = self.n4s.len() as u32;
        assert!(index <= IDX_MASK, "ART Node4 数超过句柄上限");
        self.n4s.push(node);
        KIND_N4 | index
    }

    fn alloc_n16(&mut self, node: Node16) -> u32 {
        let index = self.n16s.len() as u32;
        assert!(index <= IDX_MASK, "ART Node16 数超过句柄上限");
        self.n16s.push(node);
        KIND_N16 | index
    }

    pub fn insert(&mut self, key: u32) {
        self.root = Some(match self.root {
            None => self.alloc_leaf(key),
            Some(root) => self.insert_at(root, 0, key),
        });
    }

    fn insert_at(&mut self, node: u32, depth: usize, key: u32) -> u32 {
        match node & KIND_MASK {
            KIND_LEAF => {
                let old_key = self.leaves[(node & IDX_MASK) as usize];
                if old_key == key {
                    return node;
                }
                let common = common_prefix_keys(old_key, key, depth);
                let branch_depth = depth + common;
                assert!(branch_depth < 8, "两个不同 32 位键必须有不同 nibble");
                let old_nib = nibble(old_key, branch_depth);
                let new_nib = nibble(key, branch_depth);
                debug_assert_ne!(old_nib, new_nib);
                let new_leaf = self.alloc_leaf(key);
                let mut parent = Node4::new(pack_nibbles(key, depth, common), common as u8);
                assert!(parent.add_child(old_nib, node));
                assert!(parent.add_child(new_nib, new_leaf));
                self.alloc_n4(parent)
            }
            KIND_N4 => {
                let index = (node & IDX_MASK) as usize;
                let mut current = self.n4s[index];
                let plen = current.prefix_len as usize;
                let common = common_prefix_key_prefix(key, depth, current.prefix, plen);
                if common < plen {
                    let old_nib = prefix_nibble(current.prefix, plen, common);
                    let new_nib = nibble(key, depth + common);
                    let remain = plen - common - 1;
                    let remaining_prefix = if remain == 0 {
                        0
                    } else {
                        current.prefix & ((1u32 << (4 * remain)) - 1)
                    };
                    current.prefix = remaining_prefix;
                    current.prefix_len = remain as u8;
                    self.n4s[index] = current;
                    let new_leaf = self.alloc_leaf(key);
                    let mut parent = Node4::new(pack_nibbles(key, depth, common), common as u8);
                    assert!(parent.add_child(old_nib, node));
                    assert!(parent.add_child(new_nib, new_leaf));
                    return self.alloc_n4(parent);
                }
                let branch_depth = depth + plen;
                assert!(branch_depth < 8, "ART 内部节点分支深度越界");
                let nib = nibble(key, branch_depth);
                if let Some(child_index) = current.find(nib) {
                    let child = current.children[child_index];
                    let new_child = self.insert_at(child, branch_depth + 1, key);
                    current.children[child_index] = new_child;
                    self.n4s[index] = current;
                    return node;
                }
                let new_leaf = self.alloc_leaf(key);
                if current.add_child(nib, new_leaf) {
                    self.n4s[index] = current;
                    return node;
                }
                let mut promoted = Node16::new(current.prefix, current.prefix_len);
                for i in 0..current.len as usize {
                    promoted.children[current.keys[i] as usize] = current.children[i];
                }
                promoted.children[nib as usize] = new_leaf;
                self.alloc_n16(promoted)
            }
            KIND_N16 => {
                let index = (node & IDX_MASK) as usize;
                let mut current = self.n16s[index];
                let plen = current.prefix_len as usize;
                let common = common_prefix_key_prefix(key, depth, current.prefix, plen);
                if common < plen {
                    let old_nib = prefix_nibble(current.prefix, plen, common);
                    let new_nib = nibble(key, depth + common);
                    let remain = plen - common - 1;
                    let remaining_prefix = if remain == 0 {
                        0
                    } else {
                        current.prefix & ((1u32 << (4 * remain)) - 1)
                    };
                    current.prefix = remaining_prefix;
                    current.prefix_len = remain as u8;
                    self.n16s[index] = current;
                    let new_leaf = self.alloc_leaf(key);
                    let mut parent = Node4::new(pack_nibbles(key, depth, common), common as u8);
                    assert!(parent.add_child(old_nib, node));
                    assert!(parent.add_child(new_nib, new_leaf));
                    return self.alloc_n4(parent);
                }
                let branch_depth = depth + plen;
                assert!(branch_depth < 8, "ART 内部节点分支深度越界");
                let nib = nibble(key, branch_depth) as usize;
                let child = current.children[nib];
                if child == NONE {
                    let new_leaf = self.alloc_leaf(key);
                    current.children[nib] = new_leaf;
                    self.n16s[index] = current;
                } else {
                    let new_child = self.insert_at(child, branch_depth + 1, key);
                    current.children[nib] = new_child;
                    self.n16s[index] = current;
                }
                node
            }
            _ => unreachable!("非法句柄"),
        }
    }

    pub fn contains(&self, key: u32) -> bool {
        let mut node = match self.root {
            Some(root) => root,
            None => return false,
        };
        let mut depth = 0usize;
        loop {
            match node & KIND_MASK {
                KIND_LEAF => return self.leaves[(node & IDX_MASK) as usize] == key,
                KIND_N4 => {
                    let current = &self.n4s[(node & IDX_MASK) as usize];
                    let plen = current.prefix_len as usize;
                    if pack_nibbles(key, depth, plen) != current.prefix {
                        return false;
                    }
                    depth += plen;
                    if depth >= 8 {
                        return false;
                    }
                    let nib = nibble(key, depth);
                    match current.find(nib) {
                        Some(index) => {
                            node = current.children[index];
                            depth += 1;
                        }
                        None => return false,
                    }
                }
                KIND_N16 => {
                    let current = &self.n16s[(node & IDX_MASK) as usize];
                    let plen = current.prefix_len as usize;
                    if pack_nibbles(key, depth, plen) != current.prefix {
                        return false;
                    }
                    depth += plen;
                    if depth >= 8 {
                        return false;
                    }
                    let nib = nibble(key, depth) as usize;
                    let child = current.children[nib];
                    if child == NONE {
                        return false;
                    }
                    node = child;
                    depth += 1;
                }
                _ => unreachable!("非法句柄"),
            }
        }
    }

    pub fn node_count(&self) -> usize {
        self.leaves.len() + self.n4s.len() + self.n16s.len()
    }

    pub fn bytes(&self) -> usize {
        self.leaves.len() * std::mem::size_of::<u32>()
            + self.n4s.len() * std::mem::size_of::<Node4>()
            + self.n16s.len() * std::mem::size_of::<Node16>()
    }
}

impl Default for ArtTrie {
    fn default() -> Self {
        Self::new()
    }
}

const PATRICIA_LEAF_TAG: u32 = 0x0000_0000;
const PATRICIA_BRANCH_TAG: u32 = 0x8000_0000;
const PATRICIA_IDX_MASK: u32 = 0x7fff_ffff;

#[derive(Clone, Copy)]
struct Branch {
    bit: u8,
    left: u32,
    right: u32,
}

/// 二进制 crit-bit（路径压缩二叉 trie）。
pub struct PatriciaTrie {
    root: Option<u32>,
    leaves: Vec<u32>,
    branches: Vec<Branch>,
}

impl PatriciaTrie {
    pub fn new() -> Self {
        Self {
            root: None,
            leaves: Vec::new(),
            branches: Vec::new(),
        }
    }

    fn alloc_leaf(&mut self, key: u32) -> u32 {
        let index = self.leaves.len() as u32;
        assert!(index <= PATRICIA_IDX_MASK, "Patricia 叶子数超过句柄上限");
        self.leaves.push(key);
        PATRICIA_LEAF_TAG | index
    }

    fn alloc_branch(&mut self, bit: u8, left: u32, right: u32) -> u32 {
        let index = self.branches.len() as u32;
        assert!(index <= PATRICIA_IDX_MASK, "Patricia 分支数超过句柄上限");
        self.branches.push(Branch { bit, left, right });
        PATRICIA_BRANCH_TAG | index
    }

    fn branch_bit(key: u32, bit: u8) -> u32 {
        (key >> (31 - bit as u32)) & 1
    }

    pub fn insert(&mut self, key: u32) {
        let root = match self.root {
            Some(root) => root,
            None => {
                let leaf = self.alloc_leaf(key);
                self.root = Some(leaf);
                return;
            }
        };
        let mut existing = root;
        while existing & PATRICIA_BRANCH_TAG != 0 {
            let branch = self.branches[(existing & PATRICIA_IDX_MASK) as usize];
            existing = if Self::branch_bit(key, branch.bit) == 0 {
                branch.left
            } else {
                branch.right
            };
        }
        let existing_key = self.leaves[(existing & PATRICIA_IDX_MASK) as usize];
        if existing_key == key {
            return;
        }
        let diff = key ^ existing_key;
        let bit = diff.leading_zeros() as u8;
        let mut parent: Option<u32> = None;
        let mut current = root;
        while current & PATRICIA_BRANCH_TAG != 0 {
            let branch = self.branches[(current & PATRICIA_IDX_MASK) as usize];
            if branch.bit > bit {
                break;
            }
            parent = Some(current);
            current = if Self::branch_bit(key, branch.bit) == 0 {
                branch.left
            } else {
                branch.right
            };
        }
        let new_leaf = self.alloc_leaf(key);
        let new_branch = if Self::branch_bit(key, bit) == 0 {
            self.alloc_branch(bit, new_leaf, current)
        } else {
            self.alloc_branch(bit, current, new_leaf)
        };
        match parent {
            None => self.root = Some(new_branch),
            Some(parent_id) => {
                let index = (parent_id & PATRICIA_IDX_MASK) as usize;
                let mut branch = self.branches[index];
                if branch.left == current {
                    branch.left = new_branch;
                } else {
                    debug_assert_eq!(branch.right, current);
                    branch.right = new_branch;
                }
                self.branches[index] = branch;
            }
        }
    }

    pub fn contains(&self, key: u32) -> bool {
        let mut node = match self.root {
            Some(root) => root,
            None => return false,
        };
        while node & PATRICIA_BRANCH_TAG != 0 {
            let branch = self.branches[(node & PATRICIA_IDX_MASK) as usize];
            node = if Self::branch_bit(key, branch.bit) == 0 {
                branch.left
            } else {
                branch.right
            };
        }
        self.leaves[(node & PATRICIA_IDX_MASK) as usize] == key
    }

    pub fn node_count(&self) -> usize {
        self.leaves.len() + self.branches.len()
    }

    pub fn bytes(&self) -> usize {
        self.leaves.len() * std::mem::size_of::<u32>()
            + self.branches.len() * std::mem::size_of::<Branch>()
    }
}

impl Default for PatriciaTrie {
    fn default() -> Self {
        Self::new()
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
    fn art_finds_all_keys_and_rejects_missing() {
        let n = 2_000usize;
        let keys: Vec<u32> = (0..2 * n).map(|i| mix(i as u32)).collect();
        let mut trie = ArtTrie::new();
        for &key in &keys[..n] {
            trie.insert(key);
        }
        for &key in &keys[..n] {
            assert!(trie.contains(key), "ART 漏键 {key:#x}");
        }
        for &key in &keys[n..] {
            assert!(!trie.contains(key), "ART 误报 {key:#x}");
        }
        assert_eq!(trie.bytes() % 4, 0);
        assert!(trie.node_count() >= n);
    }

    #[test]
    fn patricia_finds_all_keys_and_rejects_missing() {
        let n = 2_000usize;
        let keys: Vec<u32> = (0..2 * n).map(|i| mix(i as u32)).collect();
        let mut trie = PatriciaTrie::new();
        for &key in &keys[..n] {
            trie.insert(key);
        }
        for &key in &keys[..n] {
            assert!(trie.contains(key), "Patricia 漏键 {key:#x}");
        }
        for &key in &keys[n..] {
            assert!(!trie.contains(key), "Patricia 误报 {key:#x}");
        }
        assert_eq!(trie.leaves.len(), n);
        assert_eq!(trie.branches.len(), n - 1);
    }

    #[test]
    fn duplicate_and_extreme_keys_are_stable() {
        let cases = [
            0x0000_0000u32,
            0xffff_ffff,
            0x8000_0000,
            0x7fff_ffff,
            0x0000_0001,
            0xffff_fffe,
        ];
        let mut art = ArtTrie::new();
        let mut pat = PatriciaTrie::new();
        for &key in &cases {
            art.insert(key);
            pat.insert(key);
        }
        let art_nodes = art.node_count();
        let pat_nodes = pat.node_count();
        for &key in &cases {
            art.insert(key);
            pat.insert(key);
        }
        assert_eq!(art.node_count(), art_nodes);
        assert_eq!(pat.node_count(), pat_nodes);
        for &key in &cases {
            assert!(art.contains(key));
            assert!(pat.contains(key));
        }
        assert!(!art.contains(0x0000_0002));
        assert!(!pat.contains(0x0000_0002));
    }

    #[test]
    fn art_promotes_node4_to_node16_with_shared_prefix() {
        // 共享高 28 bit、只在最后一个 nibble 上不同的 12 个键，触发 Node4→Node16。
        let prefix = 0x1234_5670u32;
        let keys: Vec<u32> = (0..12u32).map(|nib| prefix | nib).collect();
        let mut trie = ArtTrie::new();
        for &key in &keys {
            trie.insert(key);
        }
        assert!(!trie.n16s.is_empty(), "应至少提升一个 Node16");
        for &key in &keys {
            assert!(trie.contains(key));
        }
        assert!(!trie.contains(prefix | 0xd));
        assert!(!trie.contains(0x1234_5680));
    }

    #[test]
    fn empty_tries_are_empty() {
        let art = ArtTrie::new();
        let pat = PatriciaTrie::new();
        assert!(!art.contains(0));
        assert!(!pat.contains(0));
        assert_eq!(art.node_count(), 0);
        assert_eq!(pat.node_count(), 0);
        assert_eq!(art.bytes(), 0);
        assert_eq!(pat.bytes(), 0);
    }
}
