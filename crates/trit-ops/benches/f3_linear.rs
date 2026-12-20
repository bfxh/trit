//! CPU 可落地性基准：加权 F₃ 线性式 / Golay 伴随式 / 流式 mod-3 校验。
//!
//! 目的不是证明 CPU 一定变快，而是同输入、同输出量：
//! - 旧标量加权线性式（冻结参考，对应优化前的 `Golay11::syndrome`）
//! - 仓库现在的 `Golay11::syndrome`（6+5 分块查表 + 5 路 F₃ 平面加法）
//! - 位平面 + `popcount`（基准确立的等价实现）
//! - 2-bit 打包 + 字节 LUT 的二进制式基线
//! 运行：`cargo bench -p trit-ops --bench f3_linear`

use std::hint::black_box;
use std::time::Instant;

use trit_core::{Ternary, TriVec};
use trit_ops::gf3::{add, digit, from_digit, mul};
use trit_ops::golay::Golay11;
use trit_ops::trit::Trit;

const N: usize = 11;
const K: usize = 6;
const POW3: [u32; 11] = [1, 3, 9, 27, 81, 243, 729, 2187, 6561, 19683, 59049];

/// 与 `golay.rs::B` 一致：G = [I₆ | B]，H = [-Bᵀ | I₅]。
const B: [[u8; 5]; 6] = [
    [2, 2, 1, 2, 0],
    [0, 2, 2, 1, 2],
    [2, 2, 0, 1, 1],
    [1, 0, 1, 1, 1],
    [1, 2, 2, 2, 1],
    [1, 2, 1, 0, 2],
];

fn trit_digit(t: Trit) -> u8 {
    match t.get() {
        1 => 1,
        -1 => 2,
        _ => 0,
    }
}

fn to_ternary(t: Trit) -> Ternary {
    match t.get() {
        1 => Ternary::True,
        -1 => Ternary::Unknown,
        _ => Ternary::False,
    }
}

/// H 的 5 行系数（0/1/2），供冻结标量参考与位平面 mask 共用。
fn h_coeff() -> [[u8; N]; 5] {
    let mut h = [[0u8; N]; 5];
    for t in 0..5 {
        for i in 0..K {
            let d = B[i][t];
            h[t][i] = if d == 0 { 0 } else { 3 - d };
        }
        h[t][K + t] = 1;
    }
    h
}

fn h_rows_trit(h: &[[u8; N]; 5]) -> [[Trit; N]; 5] {
    h.map(|row| row.map(from_digit))
}

fn h_masks(h: &[[u8; N]; 5]) -> [(u16, u16); 5] {
    let mut masks = [(0u16, 0u16); 5];
    for (t, row) in h.iter().enumerate() {
        let mut pos = 0u16;
        let mut neg = 0u16;
        for (i, &c) in row.iter().enumerate() {
            match c {
                1 => pos |= 1 << i,
                2 => neg |= 1 << i,
                _ => {}
            }
        }
        masks[t] = (pos, neg);
    }
    masks
}

/// 优化前 `Golay11::syndrome` 的同款标量加权线性式，保留作基准对照。
fn scalar_syndrome(word: &[Trit], rows: &[[Trit; N]; 5]) -> u32 {
    assert_eq!(word.len(), N);
    let mut idx = 0u32;
    for (t, row) in rows.iter().enumerate() {
        let mut acc = Trit::ZERO;
        for pos in 0..N {
            acc = add(acc, mul(word[pos], row[pos]));
        }
        idx += u32::from(digit(acc)) * 3u32.pow(t as u32);
    }
    idx
}

fn pack_word(word: &[Trit]) -> (u16, u16) {
    assert_eq!(word.len(), N, "Golay word must have 11 trits");
    let mut pos = 0u16;
    let mut neg = 0u16;
    for (i, &t) in word.iter().enumerate() {
        let v = t.get();
        pos |= u16::from(v == 1) << i;
        neg |= u16::from(v == -1) << i;
    }
    (pos, neg)
}

fn bitplane_kernel(packed: (u16, u16), masks: &[(u16, u16); 5]) -> u32 {
    let (pos, neg) = packed;
    let mut idx = 0u32;
    for (t, &(cpos, cneg)) in masks.iter().enumerate() {
        let ones = (pos & cpos) | (neg & cneg);
        let twos = (neg & cpos) | (pos & cneg);
        let val = (ones.count_ones() + 2 * twos.count_ones()) % 3;
        idx += val * POW3[t];
    }
    idx
}

fn bitplane_syndrome(word: &[Trit], masks: &[(u16, u16); 5]) -> u32 {
    bitplane_kernel(pack_word(word), masks)
}

const LO_SIZE: usize = 729;
const HI_SIZE: usize = 243;

/// 6+5 trit 分块查表实现：两张 5 路 F₃ 双平面表 + 1024 项打包表。
struct SplitTables {
    lo: [(u8, u8); LO_SIZE],
    hi: [(u8, u8); HI_SIZE],
    pack: [u16; 1024],
}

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

impl SplitTables {
    fn build(h: &[[u8; N]; 5]) -> Self {
        let mut lo = [(0u8, 0u8); LO_SIZE];
        for (i, slot) in lo.iter_mut().enumerate() {
            let mut tmp = i;
            let mut acc = (0u8, 0u8);
            for pos in 0..K {
                let d = (tmp % 3) as u8;
                tmp /= 3;
                if d != 0 {
                    acc = add_planes(acc, contrib(h, pos, d));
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
                    acc = add_planes(acc, contrib(h, K + j, d));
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

    fn syndrome(&self, word: &[Trit]) -> u32 {
        assert_eq!(word.len(), N);
        let mut lo_idx = 0usize;
        for j in (0..K).rev() {
            lo_idx = lo_idx * 3 + usize::from(trit_digit(word[j]));
        }
        let mut hi_idx = 0usize;
        for j in (K..N).rev() {
            hi_idx = hi_idx * 3 + usize::from(trit_digit(word[j]));
        }
        let (one, two) = add_planes(self.lo[lo_idx], self.hi[hi_idx]);
        u32::from(self.pack[(one as usize) | ((two as usize) << 5)])
    }
}

fn reference_stream(trits: &[Trit], weights: &[i8]) -> u8 {
    let mut acc = 0i32;
    for (t, &w) in trits.iter().zip(weights) {
        acc += i32::from(t.get()) * i32::from(w);
    }
    acc.rem_euclid(3) as u8
}

fn scalar_stream(trits: &[Trit], weights: &[i8]) -> u8 {
    reference_stream(trits, weights)
}

fn bitplane_stream(x: &TriVec, wpos: &[u64], wneg: &[u64]) -> u8 {
    let ones = x.ones();
    let negs = x.unknowns();
    let mut acc = 0usize;
    for j in 0..ones.len() {
        let p = ones[j];
        let n = negs.map_or(0, |v| v[j]);
        let wp = wpos[j];
        let wn = wneg[j];
        let one_bits = (p & wp) | (n & wn);
        let two_bits = (n & wp) | (p & wn);
        acc += one_bits.count_ones() as usize + 2 * two_bits.count_ones() as usize;
    }
    (acc % 3) as u8
}

/// 从 `&[Trit]` 单遍打包成 64 位双平面并立刻 popcount，不分配中间 Vec。
fn bitplane_stream_pack_direct(trits: &[Trit], wpos: &[u64], wneg: &[u64]) -> u8 {
    let mut acc = 0usize;
    for (block, chunk) in trits.chunks(64).enumerate() {
        let mut p = 0u64;
        let mut n = 0u64;
        for (i, &t) in chunk.iter().enumerate() {
            let v = t.get();
            p |= u64::from(v == 1) << i;
            n |= u64::from(v == -1) << i;
        }
        let wp = wpos[block];
        let wn = wneg[block];
        let one_bits = (p & wp) | (n & wn);
        let two_bits = (n & wp) | (p & wn);
        acc += one_bits.count_ones() as usize + 2 * two_bits.count_ones() as usize;
    }
    (acc % 3) as u8
}

fn bitplane_stream_from_trits(trits: &[Trit], wpos: &[u64], wneg: &[u64]) -> u8 {
    let values: Vec<Ternary> = trits.iter().map(|&t| to_ternary(t)).collect();
    let x = TriVec::from_ternary(&values);
    bitplane_stream(&x, wpos, wneg)
}

fn packed_bytes(trits: &[Trit]) -> Vec<u8> {
    let (chunks, rem) = trits.as_chunks::<4>();
    assert!(rem.is_empty());
    chunks
        .iter()
        .map(|c| {
            let mut b = 0u8;
            for (j, &t) in c.iter().enumerate() {
                b |= trit_digit(t) << (2 * j);
            }
            b
        })
        .collect()
}

fn byte_lut() -> [u8; 256] {
    let mut table = [0u8; 256];
    for (b, slot) in table.iter_mut().enumerate() {
        let mut acc = 0u32;
        for j in 0..4 {
            let d = ((b >> (2 * j)) & 3) as u32;
            if d == 3 {
                continue;
            }
            let w = if j % 2 == 0 { 1 } else { 2 };
            acc += w * d;
        }
        *slot = (acc % 3) as u8;
    }
    table
}

fn lut_stream(packed: &[u8], lut: &[u8; 256]) -> u8 {
    let mut acc = 0u32;
    for &b in packed {
        acc += u32::from(lut[b as usize]);
    }
    (acc % 3) as u8
}

fn packed_scalar_stream(packed: &[u8]) -> u8 {
    let mut acc = 0u32;
    for &b in packed {
        for j in 0..4 {
            let d = ((b >> (2 * j)) & 3) as u32;
            let w = if j % 2 == 0 { 1 } else { 2 };
            acc += w * d;
        }
    }
    (acc % 3) as u8
}

fn median_ns_per_op(iters: usize, rounds: usize, mut f: impl FnMut(usize) -> u32) -> f64 {
    for _ in 0..(iters / 10).max(1) {
        black_box(f(0));
    }
    let mut samples = Vec::with_capacity(rounds);
    for _ in 0..rounds {
        let t0 = Instant::now();
        let mut acc = 0u32;
        for i in 0..iters {
            acc ^= f(i);
        }
        black_box(acc);
        samples.push(t0.elapsed().as_secs_f64() * 1e9 / iters as f64);
    }
    samples.sort_by(|a, b| a.partial_cmp(b).unwrap());
    samples[rounds / 2]
}

fn median_pass_ns(rounds: usize, mut f: impl FnMut() -> u8) -> f64 {
    for _ in 0..3 {
        black_box(f());
    }
    let mut samples = Vec::with_capacity(rounds);
    for _ in 0..rounds {
        let t0 = Instant::now();
        black_box(f());
        samples.push(t0.elapsed().as_secs_f64() * 1e9);
    }
    samples.sort_by(|a, b| a.partial_cmp(b).unwrap());
    samples[rounds / 2]
}

fn check_golay(g: &Golay11, masks: &[(u16, u16); 5], rows: &[[Trit; N]; 5], split: &SplitTables) {
    let mut word = [Trit::ZERO; N];
    for raw in 0..3usize.pow(N as u32) {
        let mut x = raw;
        for slot in &mut word {
            let d = x % 3;
            x /= 3;
            *slot = match d {
                0 => Trit::ZERO,
                1 => Trit::POS,
                _ => Trit::NEG,
            };
        }
        let want = scalar_syndrome(&word, rows);
        assert_eq!(g.syndrome(&word), want);
        assert_eq!(bitplane_syndrome(&word, masks), want);
        assert_eq!(bitplane_kernel(pack_word(&word), masks), want);
        assert_eq!(split.syndrome(&word), want);
    }
}

fn main() {
    let g = Golay11::new();
    let h = h_coeff();
    let masks = h_masks(&h);
    let rows = h_rows_trit(&h);
    let split = SplitTables::build(black_box(&h));
    check_golay(&g, &masks, &rows, &split);
    println!("F3 CPU 可行性基准（同输入 / 同输出；按批计时取中位）\n");

    let words: Vec<[Trit; N]> = (0..256u32)
        .map(|k| {
            let mut w = [Trit::ZERO; N];
            for (i, slot) in w.iter_mut().enumerate() {
                *slot = match (k as usize + i * 7 + i * i) % 3 {
                    0 => Trit::ZERO,
                    1 => Trit::POS,
                    _ => Trit::NEG,
                };
            }
            w
        })
        .collect();
    let iters = 100_000;
    let rounds = 25;
    let old_scalar = median_ns_per_op(iters, rounds, |i| {
        black_box(scalar_syndrome(black_box(words[i & 255].as_slice()), &rows))
    });
    let library = median_ns_per_op(iters, rounds, |i| {
        black_box(g.syndrome(black_box(words[i & 255].as_slice())))
    });
    let bitplane = median_ns_per_op(iters, rounds, |i| {
        black_box(bitplane_syndrome(
            black_box(words[i & 255].as_slice()),
            &masks,
        ))
    });
    let packed_words: Vec<(u16, u16)> = words.iter().map(|w| pack_word(w)).collect();
    let kernel = median_ns_per_op(iters, rounds, |i| {
        black_box(bitplane_kernel(black_box(packed_words[i & 255]), &masks))
    });
    let table = median_ns_per_op(iters, rounds, |i| {
        black_box(split.syndrome(black_box(words[i & 255].as_slice())))
    });
    println!("一、Golay [11,6,5] 伴随式（11 trit → 5 trit 索引）");
    println!("  旧标量加权线性式（冻结参考）              {old_scalar:8.2} ns/次  1.00×");
    println!(
        "  仓库现 Golay11::syndrome（6+5 分块查表）    {library:8.2} ns/次  {:.2}×",
        old_scalar / library
    );
    println!(
        "  独立位平面实现（运行时拼掩码）               {bitplane:8.2} ns/次  {:.2}×",
        old_scalar / bitplane
    );
    println!(
        "  位平面 kernel（预打包 u16 双平面，固定掩码） {kernel:8.2} ns/次  {:.2}×",
        old_scalar / kernel
    );
    println!(
        "  独立分块查表参考（同算法，运行时建表）       {table:8.2} ns/次  {:.2}×",
        old_scalar / table
    );

    let n = 1usize << 20;
    let trits: Vec<Trit> = (0..n)
        .map(|i| match (i * 17 + i / 7) % 3 {
            0 => Trit::ZERO,
            1 => Trit::POS,
            _ => Trit::NEG,
        })
        .collect();
    let weights: Vec<i8> = (0..n).map(|i| if i % 2 == 0 { 1 } else { -1 }).collect();
    let ternary: Vec<Ternary> = trits.iter().map(|&t| to_ternary(t)).collect();
    let vec = TriVec::from_ternary(&ternary);
    let mut wpos = vec![0u64; vec.words()];
    let mut wneg = vec![0u64; vec.words()];
    for i in 0..n {
        if i % 2 == 0 {
            wpos[i / 64] |= 1u64 << (i % 64);
        } else {
            wneg[i / 64] |= 1u64 << (i % 64);
        }
    }
    let packed = packed_bytes(&trits);
    let lut = byte_lut();
    let want = reference_stream(&trits, &weights);
    assert_eq!(scalar_stream(&trits, &weights), want);
    assert_eq!(bitplane_stream(&vec, &wpos, &wneg), want);
    assert_eq!(bitplane_stream_pack_direct(&trits, &wpos, &wneg), want);
    assert_eq!(bitplane_stream_from_trits(&trits, &wpos, &wneg), want);
    assert_eq!(lut_stream(&packed, &lut), want);
    assert_eq!(packed_scalar_stream(&packed), want);

    let rounds = 101;
    let scalar_ns = median_pass_ns(rounds, || scalar_stream(&trits, &weights));
    let bit_ns = median_pass_ns(rounds, || bitplane_stream(&vec, &wpos, &wneg));
    let bit_direct_ns =
        median_pass_ns(rounds, || bitplane_stream_pack_direct(&trits, &wpos, &wneg));
    let bit_pack_ns = median_pass_ns(rounds, || bitplane_stream_from_trits(&trits, &wpos, &wneg));
    let lut_ns = median_pass_ns(rounds, || lut_stream(&packed, &lut));
    let packed_scalar_ns = median_pass_ns(rounds, || packed_scalar_stream(&packed));
    println!("\n二、流式带权 mod-3 校验（n={n} trit，权重偶位 1 / 奇位 2）");
    println!("  标量 &[Trit]（1 B/trit）                  {scalar_ns:8.1} ns/轮  1.00×");
    println!(
        "  位平面 + popcount（预打包，2 bit/trit）   {bit_ns:8.1} ns/轮  {:.2}×",
        scalar_ns / bit_ns
    );
    println!(
        "  位平面单遍从 &[Trit] 打包（不分配）        {bit_direct_ns:8.1} ns/轮  {:.2}×",
        scalar_ns / bit_direct_ns
    );
    println!(
        "  位平面经 TriVec 二次打包                   {bit_pack_ns:8.1} ns/轮  {:.2}×",
        scalar_ns / bit_pack_ns
    );
    println!(
        "  2-bit 打包标量解码（2 bit/trit）          {packed_scalar_ns:8.1} ns/轮  {:.2}×",
        scalar_ns / packed_scalar_ns
    );
    println!(
        "  2-bit 打包 + 字节 LUT（2 bit/trit）       {lut_ns:8.1} ns/轮  {:.2}×",
        scalar_ns / lut_ns
    );
    println!(
        "  校验值 want={want}；标量/位平面/查表/打包解码均已断言一致；吞吐按 1 轮=n 个 trit 换算。"
    );
}
