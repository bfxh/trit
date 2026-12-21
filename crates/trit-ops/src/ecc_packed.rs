//! 双平面打包字的 GF(3) ECC 译码：直接消费 `(one, two)` 位平面。
//!
//! `one` 的 bit i = F₃ digit 1（`Trit::POS`），`two` 的 bit i = F₃ digit 2
//! （`Trit::NEG`，平衡值 `-1`）；两平面互不重叠。Golay 的 6+5 分块伴随式
//! 查表与 Hamming 的逐行 `popcount` 都不需要把块展开成 `[Trit; N]`。

use crate::gf3::{ExtendedDecode, ExtendedHamming, HammingCode};
use crate::golay::golay_syn::SynTables;
use crate::golay::{Golay11, GolayDecode, K as GOLAY_K, Leader};
use crate::trit::Trit;

const MAX_R: usize = 4;

const POW3: [u16; 6] = [1, 3, 9, 27, 81, 243];

const fn build_w6() -> [u16; 64] {
    let mut table = [0u16; 64];
    let mut mask = 0usize;
    while mask < 64 {
        let mut value = 0u16;
        let mut i = 0;
        while i < 6 {
            if (mask >> i) & 1 == 1 {
                value += POW3[i];
            }
            i += 1;
        }
        table[mask] = value;
        mask += 1;
    }
    table
}

const fn build_w5() -> [u16; 32] {
    let mut table = [0u16; 32];
    let mut mask = 0usize;
    while mask < 32 {
        let mut value = 0u16;
        let mut i = 0;
        while i < 5 {
            if (mask >> i) & 1 == 1 {
                value += POW3[i];
            }
            i += 1;
        }
        table[mask] = value;
        mask += 1;
    }
    table
}

/// 6-bit / 5-bit 掩码的 base-3 加权和：`Σ bit_i · 3^i`。
static W6: [u16; 64] = build_w6();
static W5: [u16; 32] = build_w5();

/// 5 路 F₃ 平面加法（与 `golay_syn::add_planes` 同一公式）。
#[inline(always)]
fn add_planes5(a: (u8, u8), b: (u8, u8)) -> (u8, u8) {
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

/// 直接从 11-bit 双平面构造 Golay 伴随式（6+5 分块表，不展开 trit）。
#[inline]
fn golay_syndrome_planes(syn: &SynTables, one: u16, two: u16) -> u32 {
    debug_assert_eq!((one & two) & 0x07ff, 0, "双平面不得重叠");
    let lo = usize::from(W6[(one & 0x3f) as usize]) + 2 * usize::from(W6[(two & 0x3f) as usize]);
    let hi = usize::from(W5[((one >> 6) & 0x1f) as usize])
        + 2 * usize::from(W5[((two >> 6) & 0x1f) as usize]);
    let (a1, a2) = syn.lo[lo];
    let (b1, b2) = syn.hi[hi];
    let (o, t) = add_planes5((a1, a2), (b1, b2));
    u32::from(syn.pack[(o as usize) | ((t as usize) << 5)])
}

#[inline]
fn sub_plane16(one: &mut u16, two: &mut u16, pos: usize, mag: u8) {
    let bit = 1u16 << pos;
    let mut digit = 0u8;
    if *one & bit != 0 {
        digit += 1;
    }
    if *two & bit != 0 {
        digit += 2;
    }
    let next = (digit + 3 - mag) % 3;
    *one &= !bit;
    *two &= !bit;
    if next == 1 {
        *one |= bit;
    } else if next == 2 {
        *two |= bit;
    }
}

#[inline]
fn sub_plane64(one: &mut u64, two: &mut u64, pos: usize, mag: u8) {
    let bit = 1u64 << pos;
    let mut digit = 0u8;
    if *one & bit != 0 {
        digit += 1;
    }
    if *two & bit != 0 {
        digit += 2;
    }
    let next = (digit + 3 - mag) % 3;
    *one &= !bit;
    *two &= !bit;
    if next == 1 {
        *one |= bit;
    } else if next == 2 {
        *two |= bit;
    }
}

impl Golay11 {
    /// 双平面译码：返回判定与纠错后的前 `K=6` 个消息平面（低 6 位有效）。
    pub(crate) fn decode_planes(&self, one: u16, two: u16) -> (GolayDecode, u16, u16) {
        let one = one & 0x07ff;
        let two = two & 0x07ff;
        let idx = golay_syndrome_planes(&self.syn, one, two) as usize;
        let mask = (1u16 << GOLAY_K) - 1;
        let (mut m1, mut m2) = (one & mask, two & mask);
        match self.table[idx] {
            Leader::None => (GolayDecode::Clean, m1, m2),
            Leader::One(p, mag) => {
                if usize::from(p) < GOLAY_K {
                    sub_plane16(&mut m1, &mut m2, usize::from(p), mag);
                }
                (
                    GolayDecode::Corrected1 {
                        position: usize::from(p),
                        magnitude: mag,
                    },
                    m1,
                    m2,
                )
            }
            Leader::Two(p, a, q, b) => {
                if usize::from(p) < GOLAY_K {
                    sub_plane16(&mut m1, &mut m2, usize::from(p), a);
                }
                if usize::from(q) < GOLAY_K {
                    sub_plane16(&mut m1, &mut m2, usize::from(q), b);
                }
                (
                    GolayDecode::Corrected2 {
                        errors: [(usize::from(p), a), (usize::from(q), b)],
                    },
                    m1,
                    m2,
                )
            }
        }
    }
}

/// 预计算了逐行双平面掩码的扩展 Hamming 译码器（块码表构造一次，帧复用）。
pub(crate) struct PackedHamming {
    inner: ExtendedHamming,
    n_inner: usize,
    k: usize,
    r: usize,
    row_one: [u64; MAX_R],
    row_two: [u64; MAX_R],
    table: Vec<Option<(u8, u8)>>,
}

#[inline]
fn hamming_syndrome_planes(
    r: usize,
    row_one: &[u64; MAX_R],
    row_two: &[u64; MAX_R],
    one: u64,
    two: u64,
) -> u32 {
    let mut idx = 0u32;
    let mut power = 1u32;
    for t in 0..r {
        let wp = row_one[t];
        let wn = row_two[t];
        let product_one = (one & wp) | (two & wn);
        let product_two = (one & wn) | (two & wp);
        let digit = (product_one.count_ones() + 2 * product_two.count_ones()) % 3;
        idx += digit * power;
        power *= 3;
    }
    idx
}

impl PackedHamming {
    pub(crate) fn new(r: u32) -> Self {
        let code = HammingCode::new(r).expect("r=3/4 必然可构造");
        let n_inner = code.n();
        let k = code.k();
        let rr = code.r();
        let mut row_one = [0u64; MAX_R];
        let mut row_two = [0u64; MAX_R];
        let mut word = vec![Trit::ZERO; n_inner];
        for pos in 0..n_inner {
            word[pos] = Trit::POS;
            let mut idx = code.syndrome(&word);
            word[pos] = Trit::ZERO;
            for t in 0..rr {
                let digit = idx % 3;
                idx /= 3;
                if digit == 1 {
                    row_one[t] |= 1u64 << pos;
                } else if digit == 2 {
                    row_two[t] |= 1u64 << pos;
                }
            }
        }
        let mut table = vec![None; 3usize.pow(rr as u32)];
        for pos in 0..n_inner {
            for mag in 1..=2u8 {
                let (one, two) = if mag == 1 {
                    (1u64 << pos, 0)
                } else {
                    (0, 1u64 << pos)
                };
                let idx = hamming_syndrome_planes(rr, &row_one, &row_two, one, two) as usize;
                table[idx] = Some((pos as u8, mag));
            }
        }
        Self {
            inner: ExtendedHamming::new(code),
            n_inner,
            k,
            r: rr,
            row_one,
            row_two,
            table,
        }
    }

    pub(crate) fn k(&self) -> usize {
        self.k
    }

    pub(crate) fn n(&self) -> usize {
        self.inner.n()
    }

    pub(crate) fn encode_into(&self, message: &[Trit], out: &mut [Trit]) {
        self.inner.encode_into(message, out);
    }

    /// 双平面译码：返回判定与纠错后的消息平面（低 `k` 位有效）。
    pub(crate) fn decode_planes(&self, one: u64, two: u64) -> (ExtendedDecode, u64, u64) {
        let n = self.n_inner + 1;
        let full_mask = (1u64 << n) - 1;
        let o = one & full_mask;
        let t = two & full_mask;
        let msg_mask = (1u64 << self.k) - 1;
        let (mut m1, mut m2) = (o & msg_mask, t & msg_mask);
        let idx = hamming_syndrome_planes(self.r, &self.row_one, &self.row_two, o, t) as usize;
        let sum = ((o.count_ones() + 2 * t.count_ones()) % 3) as u8;
        match self.table[idx] {
            None if sum == 0 => (ExtendedDecode::Clean, m1, m2),
            None => (
                ExtendedDecode::Corrected {
                    position: self.n_inner,
                    magnitude: sum,
                },
                m1,
                m2,
            ),
            Some((pos, mag)) if sum == mag => {
                if usize::from(pos) < self.k {
                    sub_plane64(&mut m1, &mut m2, usize::from(pos), mag);
                }
                (
                    ExtendedDecode::Corrected {
                        position: usize::from(pos),
                        magnitude: mag,
                    },
                    m1,
                    m2,
                )
            }
            Some(_) => (ExtendedDecode::Suspect, m1, m2),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::gf3::{add, from_digit};

    fn planes16(word: &[Trit]) -> (u16, u16) {
        let mut one = 0u16;
        let mut two = 0u16;
        for (i, &t) in word.iter().enumerate() {
            match t.get() {
                1 => one |= 1 << i,
                -1 => two |= 1 << i,
                _ => {}
            }
        }
        (one, two)
    }

    fn planes64(word: &[Trit]) -> (u64, u64) {
        let mut one = 0u64;
        let mut two = 0u64;
        for (i, &t) in word.iter().enumerate() {
            match t.get() {
                1 => one |= 1u64 << i,
                -1 => two |= 1u64 << i,
                _ => {}
            }
        }
        (one, two)
    }

    fn decode_list(one: u16, two: u16, k: usize) -> Vec<Trit> {
        (0..k)
            .map(|i| {
                let a = (one >> i) & 1;
                let b = (two >> i) & 1;
                from_digit((a + 2 * b) as u8)
            })
            .collect()
    }

    #[test]
    fn golay_packed_matches_scalar_for_every_word() {
        let code = Golay11::new();
        let mut word = [Trit::ZERO; 11];
        let mut out = [Trit::ZERO; 11];
        for raw in 0..3usize.pow(11) {
            let mut v = raw;
            for slot in &mut word {
                *slot = from_digit((v % 3) as u8);
                v /= 3;
            }
            let scalar_verdict = code.decode_into(&word, &mut out);
            let (one, two) = planes16(&word);
            let (packed_verdict, m1, m2) = code.decode_planes(one, two);
            assert_eq!(packed_verdict, scalar_verdict, "word {raw}");
            assert_eq!(decode_list(m1, m2, GOLAY_K), out[..GOLAY_K], "word {raw}");
        }
    }

    #[test]
    fn hamming_packed_matches_scalar_on_errors() {
        let mut state = 0x1234_5678_9abc_def0u64;
        let mut next = || {
            state ^= state << 13;
            state ^= state >> 7;
            state ^= state << 17;
            state
        };
        for r in [3u32, 4] {
            let code = HammingCode::new(r).expect("r=3/4");
            let ext = ExtendedHamming::new(code.clone());
            let packed = PackedHamming::new(r);
            let n = code.n();
            let mut word = vec![Trit::ZERO; ext.n()];
            let mut out = vec![Trit::ZERO; ext.n()];
            for _ in 0..4000 {
                for slot in &mut word[..n] {
                    *slot = from_digit((next() % 3) as u8);
                }
                word[n] = from_digit((next() % 3) as u8);
                let errors = next() % 4;
                for _ in 0..errors {
                    let pos = (next() as usize) % ext.n();
                    let mag = (next() % 2) as u8 + 1;
                    word[pos] = add(word[pos], from_digit(mag));
                }
                let scalar_verdict = ext.decode_into(&word, &mut out);
                let (one, two) = planes64(&word);
                let (packed_verdict, m1, m2) = packed.decode_planes(one, two);
                assert_eq!(packed_verdict, scalar_verdict, "r={r} word={word:?}");
                let packed_msg: Vec<Trit> = (0..code.k())
                    .map(|i| from_digit((((m1 >> i) & 1) + 2 * ((m2 >> i) & 1)) as u8))
                    .collect();
                assert_eq!(packed_msg, out[..code.k()], "r={r} word={word:?}");
            }
        }
    }
}
