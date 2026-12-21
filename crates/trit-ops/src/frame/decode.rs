//! 帧解码的打包路径：tryte → 双平面 → 位平面 ECC / 校验 / 字节。
//!
//! 不再先把 `Trytes` 展开成 `Vec<Trit>`：逐块从 tryte 字节流取 5-trit
//! 查表位平面，直接喂给 Golay / Hamming 的双平面译码；纠错后的消息
//! 也写回两张 64-bit 位平面，随后用预计算的 m-序列字相位权重平面做
//! 6 路 F₃ 线性校验，最后按 6 trit/字节从位平面还原字节。

use super::checksum::SEQ;
use super::{CHECK_TRITS, FrameCodec, FrameReject, FrameResult, Inner, TRITS_PER_BYTE};
use crate::gf3::ExtendedDecode;
use crate::golay::GolayDecode;

const SEQ_LEN: usize = 728;
const WORD_PHASES: usize = 91; // 728 / gcd(64, 728)

/// 5 trit/byte 的 tryte 码 → 两张 5-bit 平面（bit i 对应第 i 个 trit）。
const fn build_tryte_planes() -> [(u8, u8); 243] {
    let mut table = [(0u8, 0u8); 243];
    let mut code = 0usize;
    while code < 243 {
        let mut c = code;
        let mut one = 0u8;
        let mut two = 0u8;
        let mut i = 0;
        while i < 5 {
            let digit = c % 3;
            c /= 3;
            // 线格式 digit：0 = Trit::NEG(-1) → F₃ 2 平面，2 = POS → 1 平面。
            if digit == 0 {
                two |= 1 << i;
            } else if digit == 2 {
                one |= 1 << i;
            }
            i += 1;
        }
        table[code] = (one, two);
        code += 1;
    }
    table
}

static TRYTE_PLANES: [(u8, u8); 243] = build_tryte_planes();

/// 从 tryte 码流顺序取任意宽度（≤41）的块平面，跨字节用 64-bit 缓冲。
struct BlockReader<'a> {
    codes: &'a [u8],
    next: usize,
    buf_one: u64,
    buf_two: u64,
    avail: u32,
}

impl<'a> BlockReader<'a> {
    fn new(codes: &'a [u8]) -> Self {
        Self {
            codes,
            next: 0,
            buf_one: 0,
            buf_two: 0,
            avail: 0,
        }
    }

    #[inline]
    fn next_block(&mut self, width: usize) -> (u64, u64) {
        while self.avail < width as u32 {
            let code = self.codes[self.next] as usize;
            self.next += 1;
            let (one, two) = TRYTE_PLANES[code];
            self.buf_one |= u64::from(one) << self.avail;
            self.buf_two |= u64::from(two) << self.avail;
            self.avail += 5;
        }
        let mask = if width == 64 {
            u64::MAX
        } else {
            (1u64 << width) - 1
        };
        let one = self.buf_one & mask;
        let two = self.buf_two & mask;
        self.buf_one >>= width;
        self.buf_two >>= width;
        self.avail -= width as u32;
        (one, two)
    }
}

/// 把 `width`（≤36）位的消息平面写入重建流的 `bit` 起始位。
#[inline]
fn put_planes(one: &mut [u64], two: &mut [u64], bit: usize, m1: u64, m2: u64, width: usize) {
    let mask = (1u64 << width) - 1;
    let m1 = m1 & mask;
    let m2 = m2 & mask;
    let word = bit >> 6;
    let shift = bit & 63;
    one[word] |= m1 << shift;
    two[word] |= m2 << shift;
    if shift + width > 64 {
        let up = 64 - shift;
        one[word + 1] |= m1 >> up;
        two[word + 1] |= m2 >> up;
    }
}

#[inline]
fn read_bits(planes: &[u64], offset: usize, width: usize) -> u64 {
    let word = offset >> 6;
    let shift = offset & 63;
    let mut bits = planes[word] >> shift;
    if shift + width > 64 {
        bits |= planes[word + 1] << (64 - shift);
    }
    bits & ((1u64 << width) - 1)
}

/// 每个字起始相位（`64*w mod 728` 只依赖 `w mod 91`）的 6 路权重平面。
const fn build_weight_planes() -> [[(u64, u64); WORD_PHASES]; CHECK_TRITS] {
    let mut table = [[(0u64, 0u64); WORD_PHASES]; CHECK_TRITS];
    let mut j = 0;
    while j < CHECK_TRITS {
        let mut p = 0;
        while p < WORD_PHASES {
            let base = p * 64;
            let mut one = 0u64;
            let mut two = 0u64;
            let mut b = 0;
            while b < 64 {
                let weight = SEQ[(base + b + j) % SEQ_LEN];
                if weight == 1 {
                    one |= 1u64 << b;
                } else if weight == 2 {
                    two |= 1u64 << b;
                }
                b += 1;
            }
            table[j][p] = (one, two);
            p += 1;
        }
        j += 1;
    }
    table
}

static WEIGHT_PLANES: [[(u64, u64); WORD_PHASES]; CHECK_TRITS] = build_weight_planes();

/// 从载荷位平面直接算 6 路 m-序列加权和（F₃ 标准位 0/1/2）。
fn checksum_planes(one: &[u64], two: &[u64], len: usize) -> [u8; CHECK_TRITS] {
    let mut acc = [0u32; CHECK_TRITS];
    let full = len >> 6;
    let rem = len & 63;
    for w in 0..full {
        let x1 = one[w];
        let x2 = two[w];
        let phase = w % WORD_PHASES;
        for (j, slot) in acc.iter_mut().enumerate() {
            let (wp, wn) = WEIGHT_PLANES[j][phase];
            let product_one = (x1 & wp) | (x2 & wn);
            let product_two = (x1 & wn) | (x2 & wp);
            *slot += product_one.count_ones() + 2 * product_two.count_ones();
        }
    }
    if rem > 0 {
        let mask = (1u64 << rem) - 1;
        let x1 = one[full] & mask;
        let x2 = two[full] & mask;
        let phase = full % WORD_PHASES;
        for (j, slot) in acc.iter_mut().enumerate() {
            let (wp, wn) = WEIGHT_PLANES[j][phase];
            let product_one = (x1 & wp) | (x2 & wn);
            let product_two = (x1 & wn) | (x2 & wp);
            *slot += product_one.count_ones() + 2 * product_two.count_ones();
        }
    }
    let mut out = [0u8; CHECK_TRITS];
    for (slot, value) in out.iter_mut().zip(acc) {
        *slot = (value % 3) as u8;
    }
    out
}

const fn build_val6() -> [u16; 64] {
    let mut table = [0u16; 64];
    let mut mask = 0usize;
    while mask < 64 {
        let mut value = 0u16;
        let mut k = 0;
        while k < TRITS_PER_BYTE {
            if (mask >> k) & 1 == 1 {
                value += POW3_6[k];
            }
            k += 1;
        }
        table[mask] = value;
        mask += 1;
    }
    table
}

const POW3_6: [u16; 6] = [1, 3, 9, 27, 81, 243];
static VAL6: [u16; 64] = build_val6();

#[inline]
fn digit_at(one: &[u64], two: &[u64], pos: usize) -> u8 {
    let word = pos >> 6;
    let bit = 1u64 << (pos & 63);
    if one[word] & bit != 0 {
        1
    } else if two[word] & bit != 0 {
        2
    } else {
        0
    }
}

pub(super) fn decode_blocks(
    codec: &FrameCodec,
    payload_len: usize,
    payload_trits_len: usize,
    stream_len: usize,
    padded_len: usize,
    blocks: usize,
    codes: &[u8],
) -> FrameResult {
    let words = padded_len.div_ceil(64);
    let mut one = vec![0u64; words];
    let mut two = vec![0u64; words];
    let mut reader = BlockReader::new(codes);
    let mut repairs = 0u32;
    for block in 0..blocks {
        let (o, t) = reader.next_block(codec.n);
        let (m1, m2) = match &codec.inner {
            Inner::Golay(g) => match g.decode_planes(o as u16, t as u16) {
                (GolayDecode::Clean, m1, m2) => (u64::from(m1), u64::from(m2)),
                (GolayDecode::Corrected1 { .. }, m1, m2) => {
                    repairs += 1;
                    (u64::from(m1), u64::from(m2))
                }
                (GolayDecode::Corrected2 { .. }, _, _) => {
                    return FrameResult::Rejected(FrameReject::DoubleErrorBlock(block));
                }
            },
            Inner::Hamming(h) => match h.decode_planes(o, t) {
                (ExtendedDecode::Clean, m1, m2) => (m1, m2),
                (ExtendedDecode::Corrected { .. }, m1, m2) => {
                    repairs += 1;
                    (m1, m2)
                }
                (ExtendedDecode::Suspect, _, _) => {
                    return FrameResult::Rejected(FrameReject::MultiErrorBlock(block));
                }
            },
        };
        put_planes(&mut one, &mut two, block * codec.k, m1, m2, codec.k);
    }
    let recomputed = checksum_planes(&one, &two, payload_trits_len);
    for (i, &expected) in recomputed.iter().enumerate() {
        if digit_at(&one, &two, payload_trits_len + i) != expected {
            return FrameResult::Rejected(FrameReject::Checksum);
        }
    }
    debug_assert_eq!(stream_len, payload_trits_len + CHECK_TRITS);
    let mut payload = Vec::with_capacity(payload_len);
    for byte in 0..payload_len {
        let offset = byte * TRITS_PER_BYTE;
        let ones = read_bits(&one, offset, TRITS_PER_BYTE) as usize;
        let twos = read_bits(&two, offset, TRITS_PER_BYTE) as usize;
        let value = VAL6[ones] + 2 * VAL6[twos];
        if value > 255 {
            return FrameResult::Rejected(FrameReject::ByteRange);
        }
        payload.push(value as u8);
    }
    if repairs == 0 {
        FrameResult::Clean(payload)
    } else {
        FrameResult::Healed { payload, repairs }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::frame::checksum::checksum;
    use crate::frame::{FrameCode, decode_line, encode_line};
    use crate::trit::Trit;

    fn sample_trits(len: usize) -> Vec<Trit> {
        let mut state = 0x9E37_79B9_7F4A_7C15u64 ^ len as u64;
        (0..len)
            .map(|_| {
                state ^= state << 13;
                state ^= state >> 7;
                state ^= state << 17;
                match state % 3 {
                    0 => Trit::NEG,
                    1 => Trit::ZERO,
                    _ => Trit::POS,
                }
            })
            .collect()
    }

    fn planes(trits: &[Trit]) -> (Vec<u64>, Vec<u64>) {
        let mut one = vec![0u64; trits.len().div_ceil(64)];
        let mut two = vec![0u64; trits.len().div_ceil(64)];
        for (i, &t) in trits.iter().enumerate() {
            match t.get() {
                1 => one[i >> 6] |= 1u64 << (i & 63),
                -1 => two[i >> 6] |= 1u64 << (i & 63),
                _ => {}
            }
        }
        (one, two)
    }

    #[test]
    fn checksum_planes_matches_scalar_across_lengths() {
        for len in [0usize, 1, 5, 6, 63, 64, 65, 127, 128, 129, 1000, 2478, 5000] {
            let trits = sample_trits(len);
            let (one, two) = planes(&trits);
            assert_eq!(
                checksum_planes(&one, &two, len),
                checksum(&trits),
                "len {len}"
            );
        }
    }

    #[test]
    fn tryte_reader_matches_expanded_trits() {
        let trits = sample_trits(506);
        let trytes = crate::pack::Trytes::from_trits(&trits);
        let expanded = trytes.to_trits();
        assert_eq!(expanded, trits);
        let mut reader = BlockReader::new(trytes.codes());
        let mut got = Vec::new();
        for block in trits.chunks(11) {
            let (one, two) = reader.next_block(11);
            for i in 0..block.len() {
                let d = ((one >> i) & 1) as u8 + 2 * ((two >> i) & 1) as u8;
                got.push(match d {
                    1 => Trit::POS,
                    2 => Trit::NEG,
                    _ => Trit::ZERO,
                });
            }
        }
        assert_eq!(got, expanded);
    }

    #[test]
    fn every_frame_code_roundtrips_through_packed_decode() {
        for code in [
            FrameCode::Golay11,
            FrameCode::Hamming13,
            FrameCode::Hamming41,
        ] {
            for len in [0usize, 1, 7, 64, 413, 1024] {
                let payload: Vec<u8> = (0..len)
                    .map(|i| ((i * 37 + len * 11) & 0xff) as u8)
                    .collect();
                let line = encode_line(code, &payload);
                match decode_line(&line) {
                    FrameResult::Clean(back) => assert_eq!(back, payload, "{code:?} {len}"),
                    other => panic!("{code:?} {len}: {other:?}"),
                }
            }
        }
    }
}
