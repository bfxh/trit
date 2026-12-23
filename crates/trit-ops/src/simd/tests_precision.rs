//! 浮点 AVX2 内核的**位精确护栏**（真机差分 + 边界 + 特殊值）。
//!
//! `tests.rs` 的浮点差分按 `1e-3` 容差比较；这里用可精确表示的整数/二进小数
//! 输入，要求 AVX2 与标量回退 `f32::to_bits()` 完全一致，覆盖：
//! - `row_dot_mask` 的 8 位掩码空间穷举（带权 `x` + 非活跃车道塞满 NaN/Inf/极值）；
//! - `row_dot_mask2` 的两行独立位精确（与单行版逐位一致）；
//! - `row_dot_f32` / `row_dot_f16` / `row_dot_q4` 的块边界、尾块、空行；
//! - NaN / ±Inf / ±0 / subnormal / MAX 与掩码外特殊值不污染结果。
use super::*;

fn assert_same_bits(got: f32, want: f32, what: &str) {
    assert_eq!(
        got.to_bits(),
        want.to_bits(),
        "{what}: got={got} ({:#010x}) want={want} ({:#010x})",
        got.to_bits(),
        want.to_bits()
    );
}

fn assert_same_class(a: f32, b: f32, what: &str) {
    if a.is_nan() {
        assert!(b.is_nan(), "{what}: avx2=NaN scalar={b}");
    } else {
        assert_same_bits(b, a, what);
    }
}

fn special_tail(x: &mut [f32]) {
    for (i, slot) in x.iter_mut().enumerate().skip(8) {
        *slot = match i % 6 {
            0 => f32::NAN,
            1 => f32::INFINITY,
            2 => f32::NEG_INFINITY,
            3 => f32::MAX,
            4 => f32::MIN_POSITIVE,
            _ => f32::from_bits(1),
        };
    }
}

/// `x[k] = 2^k`（k=0..8）使每个掩码位有唯一权重；高 56 道填 NaN/Inf/极值，
/// 掩码只覆盖低 8 位 ⇒ 既穷举全部 3^8 互斥掩码，又验证非活跃特殊值被清零。
#[test]
fn mask_exhaustive_byte_weighted_bitwise() {
    if !avx2() {
        return;
    }
    let mut x = [0.0f32; 64];
    for (k, slot) in x.iter_mut().take(8).enumerate() {
        *slot = (1u32 << k) as f32;
    }
    special_tail(&mut x);
    for p in 0u64..256 {
        for n in 0u64..256 {
            if p & n != 0 {
                continue;
            }
            // SAFETY: 单个字，x 长度 64 覆盖整行。
            let fast = unsafe { imp::row_dot_mask(&[p], &[n], &x) };
            let slow = unsafe { scalar::row_dot_mask(&[p], &[n], &x) };
            let want = ((p as i32) - (n as i32)) as f32;
            assert_same_bits(fast, want, "weighted mask byte");
            assert_same_bits(slow, want, "weighted scalar mask byte");
        }
    }
}

/// 两行版对低 8 位掩码空间的穷举：第二行用旋转一格的掩码，确保两行结果
/// 各自与单行版逐位一致，且行间不串扰（含非活跃车道特殊值）。
#[test]
fn mask2_exhaustive_byte_bitwise() {
    if !avx2() {
        return;
    }
    let mut x = [0.0f32; 64];
    for (k, slot) in x.iter_mut().take(8).enumerate() {
        *slot = (1u32 << k) as f32;
    }
    special_tail(&mut x);
    for p in 0u64..256 {
        for n in 0u64..256 {
            if p & n != 0 {
                continue;
            }
            let pb = ((p << 1) | (p >> 7)) & 0xFF;
            let nb = ((n << 1) | (n >> 7)) & 0xFF;
            // SAFETY: 两个单字行，x 长度 64 覆盖整行。
            let (a2, b2) = unsafe { imp::row_dot_mask2(&[p], &[n], &[pb], &[nb], &x) };
            // SAFETY: 同上。
            let (a, b) = unsafe {
                (
                    imp::row_dot_mask(&[p], &[n], &x),
                    imp::row_dot_mask(&[pb], &[nb], &x),
                )
            };
            assert_same_bits(a2, a, "mask2 row a");
            assert_same_bits(b2, b, "mask2 row b");
            assert_same_bits(a, ((p as i32) - (n as i32)) as f32, "mask2 single a");
            assert_same_bits(b, ((pb as i32) - (nb as i32)) as f32, "mask2 single b");
        }
    }
}

/// 多字行走 `base = b * 64`，整数输入下与标量逐位一致；高/低位组合覆盖。
#[test]
fn mask_two_words_high_low_exact() {
    if !avx2() {
        return;
    }
    let x: Vec<f32> = (0..128).map(|i| ((i % 13) as f32) - 6.0).collect();
    let p = [0x0123_4567_89AB_CDEFu64, 0xF0F0_0F0F_AAAA_5555];
    let n = [!p[0], !p[1]];
    // SAFETY: 两个字行，x 长度 128。
    let fast = unsafe { imp::row_dot_mask(&p, &n, &x) };
    let slow = unsafe { scalar::row_dot_mask(&p, &n, &x) };
    assert_same_bits(fast, slow, "two-word mask");
}

#[test]
fn mask_special_lane_selection() {
    if !avx2() {
        return;
    }
    let mut x = [0.0f32; 64];
    for (k, slot) in x.iter_mut().take(8).enumerate() {
        *slot = (1u32 << k) as f32;
    }
    special_tail(&mut x);
    // SAFETY: 单字行，x 长度 64。
    let got = unsafe { imp::row_dot_mask(&[0xAA], &[0x55], &x) };
    assert_same_bits(got, 85.0, "masked special tail");

    let mut pick = [0.0f32; 64];
    pick[0] = f32::NAN;
    // SAFETY: 单字行，x 长度 64。
    assert!(unsafe { imp::row_dot_mask(&[1], &[0], &pick) }.is_nan());

    pick[0] = f32::INFINITY;
    // SAFETY: 同上。
    let inf = unsafe { imp::row_dot_mask(&[1], &[0], &pick) };
    assert_same_bits(inf, f32::INFINITY, "active +Inf lane");

    pick[1] = f32::NEG_INFINITY;
    // SAFETY: 同上。
    assert!(unsafe { imp::row_dot_mask(&[3], &[0], &pick) }.is_nan());

    pick[0] = f32::MAX;
    pick[1] = f32::MAX;
    // SAFETY: 同上。
    let over = unsafe { imp::row_dot_mask(&[3], &[0], &pick) };
    assert_eq!(over, f32::INFINITY);

    let mut neg_zero = [0.0f32; 64];
    neg_zero[0] = -0.0;
    // SAFETY: 同上；活跃 -0.0 不应改变 +0.0 累加器的符号位。
    let z = unsafe { imp::row_dot_mask(&[1], &[0], &neg_zero) };
    assert_same_bits(z, 0.0, "active -0 lane");
}

#[test]
fn f32_prefix_lengths_bitwise_exact() {
    if !avx2() {
        return;
    }
    let nmax = 129usize;
    let w: Vec<f32> = (0..nmax)
        .map(|i| ((i * 7 % 5) as f32 - 2.0) * 0.5)
        .collect();
    let x: Vec<f32> = (0..nmax).map(|i| ((i * 3 % 7) as f32) - 3.0).collect();
    for n in 0..=nmax {
        // SAFETY: 等长切片。
        let fast = unsafe { imp::row_dot_f32(&w[..n], &x[..n]) };
        let slow = unsafe { scalar::row_dot_f32(&w[..n], &x[..n]) };
        assert_same_bits(fast, slow, &format!("f32 prefix n={n}"));
    }
}

#[test]
fn f32_special_values_guardrails() {
    if !avx2() {
        return;
    }
    // 空行：两侧都必须 +0.0（不是 -0.0）。
    // SAFETY: 空切片。
    let empty = unsafe { imp::row_dot_f32(&[], &[]) };
    assert_same_bits(empty, 0.0, "f32 empty avx2");
    // SAFETY: 空切片。
    let empty_s = unsafe { scalar::row_dot_f32(&[], &[]) };
    assert_same_bits(empty_s, 0.0, "f32 empty scalar");

    let one = |wv: f32, xv: f32| -> (f32, f32) {
        // SAFETY: 单元素等长切片。
        unsafe {
            (
                imp::row_dot_f32(&[wv], &[xv]),
                scalar::row_dot_f32(&[wv], &[xv]),
            )
        }
    };
    let (a, b) = one(f32::NAN, 1.0);
    assert!(a.is_nan() && b.is_nan(), "f32 NaN");
    let (a, b) = one(f32::INFINITY, 2.0);
    assert_same_bits(a, f32::INFINITY, "f32 +Inf");
    assert_same_bits(b, f32::INFINITY, "f32 +Inf scalar");
    let (a, b) = one(f32::NEG_INFINITY, 2.0);
    assert_same_bits(a, f32::NEG_INFINITY, "f32 -Inf");
    assert_same_bits(b, f32::NEG_INFINITY, "f32 -Inf scalar");
    let (a, b) = one(f32::MAX, 2.0);
    assert_same_bits(a, f32::INFINITY, "f32 MAX overflow");
    assert_same_bits(b, f32::INFINITY, "f32 MAX overflow scalar");
    let (a, b) = one(f32::MIN_POSITIVE, 1.0);
    assert_same_bits(a, f32::MIN_POSITIVE, "f32 MIN_POSITIVE");
    assert_same_bits(b, f32::MIN_POSITIVE, "f32 MIN_POSITIVE scalar");
    let sub = f32::from_bits(1);
    let (a, b) = one(sub, 1.0);
    assert_same_bits(a, sub, "f32 subnormal");
    assert_same_bits(b, sub, "f32 subnormal scalar");

    // 尾块（n=33）与向量块（n=32）里的 NaN / ±Inf。
    let mut w = vec![1.0f32; 33];
    let x = vec![1.0f32; 33];
    w[32] = f32::NAN;
    // SAFETY: 等长切片。
    let a = unsafe { imp::row_dot_f32(&w, &x) };
    let b = unsafe { scalar::row_dot_f32(&w, &x) };
    assert!(a.is_nan() && b.is_nan(), "f32 tail NaN");

    let mut w = vec![0.0f32; 32];
    w[0] = f32::INFINITY;
    w[8] = f32::NEG_INFINITY;
    // SAFETY: 等长切片。
    let a = unsafe { imp::row_dot_f32(&w, &x[..32]) };
    let b = unsafe { scalar::row_dot_f32(&w, &x[..32]) };
    assert!(a.is_nan() && b.is_nan(), "f32 Inf + -Inf");

    let w = vec![f32::INFINITY; 32];
    let zeros = vec![0.0f32; 32];
    // SAFETY: 等长切片。
    let a = unsafe { imp::row_dot_f32(&w, &zeros) };
    let b = unsafe { scalar::row_dot_f32(&w, &zeros) };
    assert!(a.is_nan() && b.is_nan(), "f32 Inf * 0");
}

#[test]
fn f16_prefix_lengths_bitwise_exact() {
    if !avx2() {
        return;
    }
    let nmax = 65usize;
    let values = [0.5f32, 1.0, -1.5, 2.0, 0.25, -2.0, 0.0, 0.75];
    let h: Vec<u16> = (0..nmax)
        .map(|i| crate::bench::to_f16(values[i % values.len()]))
        .collect();
    let x: Vec<f32> = (0..nmax).map(|i| [2.0f32, -1.0, 4.0, 0.5][i % 4]).collect();
    for n in 0..=nmax {
        // SAFETY: 等长切片。
        let fast = unsafe { imp::row_dot_f16(&h[..n], &x[..n]) };
        let slow = unsafe { scalar::row_dot_f16(&h[..n], &x[..n]) };
        assert_same_bits(fast, slow, &format!("f16 prefix n={n}"));
    }
}

#[test]
fn f16_special_values_guardrails() {
    if !avx2() {
        return;
    }
    // SAFETY: 空切片。
    let empty = unsafe { imp::row_dot_f16(&[], &[]) };
    // SAFETY: 空切片。
    let empty_s = unsafe { scalar::row_dot_f16(&[], &[]) };
    assert_same_bits(empty, 0.0, "f16 empty avx2");
    assert_same_bits(empty_s, 0.0, "f16 empty scalar");

    let one = |h: u16, xv: f32| -> (f32, f32) {
        // SAFETY: 单元素等长切片。
        unsafe {
            (
                imp::row_dot_f16(&[h], &[xv]),
                scalar::row_dot_f16(&[h], &[xv]),
            )
        }
    };
    let (a, b) = one(0x7E00, 1.0); // f16 NaN
    assert!(a.is_nan() && b.is_nan(), "f16 NaN");
    let (a, b) = one(0x7C00, 2.0); // +Inf
    assert_same_bits(a, f32::INFINITY, "f16 +Inf");
    assert_same_bits(b, f32::INFINITY, "f16 +Inf scalar");
    let (a, b) = one(0xFC00, 2.0); // -Inf
    assert_same_bits(a, f32::NEG_INFINITY, "f16 -Inf");
    assert_same_bits(b, f32::NEG_INFINITY, "f16 -Inf scalar");
    let (a, b) = one(0x7BFF, 1.0); // max finite f16
    assert_same_bits(a, 65504.0, "f16 max finite");
    assert_same_bits(b, 65504.0, "f16 max finite scalar");
    let (a, b) = one(0x0001, 1.0); // min subnormal f16 = 2^-24
    assert_same_bits(a, f32::from_bits(0x3380_0000), "f16 min subnormal");
    assert_same_bits(b, f32::from_bits(0x3380_0000), "f16 min subnormal scalar");
    // SAFETY: F16C 单值转换。
    let neg_zero = unsafe { imp::f16_to_f32(0x8000) };
    assert_same_bits(neg_zero, -0.0, "f16 conversion -0");
    let (a, b) = one(0x8000, 1.0); // -0.0 * 1.0 加入 +0.0 累加器 → +0.0
    assert_same_bits(a, 0.0, "f16 -0 dot avx2");
    assert_same_bits(b, 0.0, "f16 -0 dot scalar");

    // 尾块（n=17）与向量块（n=16）特殊值。
    let mut h = vec![0x3C00u16; 17];
    let x = vec![1.0f32; 17];
    h[16] = 0x7E00;
    // SAFETY: 等长切片。
    let a = unsafe { imp::row_dot_f16(&h, &x) };
    let b = unsafe { scalar::row_dot_f16(&h, &x) };
    assert!(a.is_nan() && b.is_nan(), "f16 tail NaN");

    let mut h = vec![0x3C00u16; 16];
    h[15] = 0xFC00;
    // SAFETY: 等长切片。
    let a = unsafe { imp::row_dot_f16(&h, &x[..16]) };
    let b = unsafe { scalar::row_dot_f16(&h, &x[..16]) };
    assert_same_bits(a, f32::NEG_INFINITY, "f16 vector -Inf");
    assert_same_bits(b, f32::NEG_INFINITY, "f16 vector -Inf scalar");
}

fn q4_fixture(blocks: usize) -> (Vec<u8>, Vec<i8>, Vec<f32>) {
    let mut w = Vec::with_capacity(blocks * 18);
    for b in 0..blocks {
        // scale = f16 1.0（little-endian 0x3C00）
        w.extend_from_slice(&[0x00, 0x3C]);
        for i in 0..16 {
            w.push((((i * 7 + b * 13) & 0x0F) | (((i * 5 + 3) & 0x0F) << 4)) as u8);
        }
    }
    let qx: Vec<i8> = (0..blocks * 32).map(|i| ((i % 7) as i8) - 3).collect();
    let dx: Vec<f32> = (0..blocks)
        .map(|b| [1.0f32, -2.0, 0.5, 4.0][b % 4])
        .collect();
    (w, qx, dx)
}

#[test]
fn q4_block_boundaries_bitwise_exact() {
    if !avx2() {
        return;
    }
    let (w, qx, dx) = q4_fixture(4);
    for blocks in 0..=4usize {
        let wb = &w[..blocks * 18];
        // SAFETY: wb 覆盖 blocks 块，qx/dx 长度覆盖。
        let fast = unsafe { imp::row_dot_q4(wb, &qx[..blocks * 32], &dx[..blocks]) };
        let slow = unsafe { scalar::row_dot_q4(wb, &qx[..blocks * 32], &dx[..blocks]) };
        assert_same_bits(fast, slow, &format!("q4 blocks={blocks}"));
        if blocks > 0 {
            // 尾部多出的不足 18 字节应被忽略。
            let extra = &w[..blocks * 18 + 7.min(w.len() - blocks * 18)];
            // SAFETY: floor(len/18) 仍为 blocks。
            let fast2 = unsafe { imp::row_dot_q4(extra, &qx[..blocks * 32], &dx[..blocks]) };
            assert_same_bits(fast2, fast, &format!("q4 ragged tail blocks={blocks}"));
        }
    }
    // SAFETY: 空行。
    let empty = unsafe { imp::row_dot_q4(&[], &[], &[]) };
    // SAFETY: 空行。
    let empty_s = unsafe { scalar::row_dot_q4(&[], &[], &[]) };
    assert_same_bits(empty, 0.0, "q4 empty avx2");
    assert_same_bits(empty_s, 0.0, "q4 empty scalar");
}

#[test]
fn q4_special_scale_guardrails() {
    if !avx2() {
        return;
    }
    // 一字节块：scale + 16 个 0x00（lo=-8, hi=-8）；qx 全 1 ⇒ 每 lane -8。
    fn block(scale: [u8; 2], nibble: u8) -> Vec<u8> {
        let mut w = vec![scale[0], scale[1]];
        w.extend(std::iter::repeat_n(nibble, 16));
        w
    }
    let qx = vec![1i8; 32];
    let dx = [1.0f32];
    let check = |w: &[u8], what: &str| {
        // SAFETY: 单块，qx/dx 覆盖。
        let a = unsafe { imp::row_dot_q4(w, &qx, &dx) };
        let b = unsafe { scalar::row_dot_q4(w, &qx, &dx) };
        assert_same_class(a, b, what);
    };
    check(&block([0x00, 0x7C], 0x00), "q4 scale +Inf"); // f16 +Inf
    check(&block([0x00, 0xFC], 0x00), "q4 scale -Inf"); // f16 -Inf
    check(&block([0x00, 0x7E], 0x00), "q4 scale NaN"); // f16 NaN
    let w = block([0x00, 0x3C], 0x00); // scale 1.0
    let nan_dx = [f32::NAN];
    // SAFETY: 单块。
    let a = unsafe { imp::row_dot_q4(&w, &qx, &nan_dx) };
    let b = unsafe { scalar::row_dot_q4(&w, &qx, &nan_dx) };
    assert!(a.is_nan() && b.is_nan(), "q4 dx NaN");
    let mut w_zero = block([0x00, 0x3C], 0x00);
    w_zero[0] = 0x00;
    w_zero[1] = 0x00; // scale 0.0
    // SAFETY: 单块。
    let a = unsafe { imp::row_dot_q4(&w_zero, &qx, &dx) };
    let b = unsafe { scalar::row_dot_q4(&w_zero, &qx, &dx) };
    assert_same_bits(a, 0.0, "q4 zero scale avx2");
    assert_same_bits(b, 0.0, "q4 zero scale scalar");
}
