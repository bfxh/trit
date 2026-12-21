//! `Golay11::syndrome` 的 6+5 trit 分块查表实现。
//!
//! 11 个输入 trit 拆成前 `K=6` / 后 `N-K=5` 两段，各查一张 5 路 F₃
//! 伴随式双平面表（729 + 243 项），按位做 mod-3 加法，再查 1024 项
//! 打包表得到 base-3 伴随式索引。

use crate::golay::{K, N};
use crate::trit::Trit;

/// 5 个伴随式 trit 的 base-3 权。
const POW3: [u32; 5] = [1, 3, 9, 27, 81];

/// 6 trit 前缀表大小 = 3⁶；5 trit 后缀表大小 = 3⁵。
const LO_SIZE: usize = 729;
const HI_SIZE: usize = 243;

/// 合法 trit `{-1,0,1}` → 标准位 `{2,0,1}` 的快速映射。
#[inline(always)]
fn digit_fast(t: Trit) -> u8 {
    match t.get() {
        1 => 1,
        -1 => 2,
        _ => 0,
    }
}

/// 从切片 `[start, start+len)` 构造 little-endian base-3 索引。
#[inline(always)]
fn chunk_index(word: &[Trit; N], start: usize, len: usize) -> usize {
    let mut idx = 0usize;
    for j in (0..len).rev() {
        idx = idx * 3 + usize::from(digit_fast(word[start + j]));
    }
    idx
}

/// 5 路 F₃ 加法：两位平面 `(one, two)` 相加，低 5 位有效。
#[inline]
fn add_planes(a: (u8, u8), b: (u8, u8)) -> (u8, u8) {
    let (a1, a2) = a;
    let (b1, b2) = b;
    let na1 = !a1 & 0x1f;
    let na2 = !a2 & 0x1f;
    let nb1 = !b1 & 0x1f;
    let nb2 = !b2 & 0x1f;
    let c1 = (na1 & na2 & b1) | (a1 & nb1 & nb2) | (a2 & b2);
    let c2 = (na1 & na2 & b2) | (a2 & nb1 & nb2) | (a1 & b1);
    (c1 & 0x1f, c2 & 0x1f)
}

/// 单个位置的三值系数乘以 `d` 后的 5 路伴随式贡献平面。
#[inline]
fn contrib(h: &[[u8; N]; 5], pos: usize, d: u8) -> (u8, u8) {
    let mut one = 0u8;
    let mut two = 0u8;
    for (t, row) in h.iter().enumerate() {
        match (row[pos] * d) % 3 {
            1 => one |= 1 << t,
            2 => two |= 1 << t,
            _ => {}
        }
    }
    (one, two)
}

/// 分块伴随式表。
#[derive(Debug, Clone, PartialEq, Eq)]
pub(crate) struct SynTables {
    pub(crate) lo: [(u8, u8); LO_SIZE],
    pub(crate) hi: [(u8, u8); HI_SIZE],
    pub(crate) pack: [u16; 1024],
}

impl SynTables {
    /// 由 `H = [-Bᵀ | I₅]` 的 5 行构造两张分块表与打包表。
    pub(crate) fn build(h_rows: &[[Trit; N]; 5]) -> Self {
        let mut h = [[0u8; N]; 5];
        for (t, row) in h_rows.iter().enumerate() {
            for (i, &c) in row.iter().enumerate() {
                h[t][i] = digit_fast(c);
            }
        }
        let mut lo = [(0u8, 0u8); LO_SIZE];
        for (i, slot) in lo.iter_mut().enumerate() {
            let mut tmp = i;
            let mut acc = (0u8, 0u8);
            for pos in 0..K {
                let d = (tmp % 3) as u8;
                tmp /= 3;
                if d != 0 {
                    acc = add_planes(acc, contrib(&h, pos, d));
                }
            }
            *slot = acc;
        }
        let mut hi = [(0u8, 0u8); HI_SIZE];
        for (i, slot) in hi.iter_mut().enumerate() {
            let mut tmp = i;
            let mut acc = (0u8, 0u8);
            for j in 0..(N - K) {
                let d = (tmp % 3) as u8;
                tmp /= 3;
                if d != 0 {
                    acc = add_planes(acc, contrib(&h, K + j, d));
                }
            }
            *slot = acc;
        }
        let mut pack = [0u16; 1024];
        for one in 0..32u16 {
            for two in 0..32u16 {
                let mut idx = 0u16;
                for (t, &w) in POW3.iter().enumerate() {
                    let d = if (one >> t) & 1 == 1 {
                        1
                    } else if (two >> t) & 1 == 1 {
                        2
                    } else {
                        0
                    };
                    idx += d * w as u16;
                }
                pack[(one as usize) | ((two as usize) << 5)] = idx;
            }
        }
        Self { lo, hi, pack }
    }

    /// 查两张分块表、合并 5 路平面、打包为伴随式索引。
    #[inline]
    pub(crate) fn syndrome(&self, word: &[Trit; N]) -> u32 {
        let a = self.lo[chunk_index(word, 0, K)];
        let b = self.hi[chunk_index(word, K, N - K)];
        let (one, two) = add_planes(a, b);
        u32::from(self.pack[(one as usize) | ((two as usize) << 5)])
    }
}
