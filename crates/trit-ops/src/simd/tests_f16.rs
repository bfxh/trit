//! f16 转换与 `row_dot_f16` 的位模式穷举 / 可复现随机差分护栏。
//!
//! 覆盖两层实现：`imp::f16_to_f32`（F16C 单值）与 `imp::row_dot_f16`（F16C 向量
//! 转换 + FMA 累加 + 横向求和），参考端是 `scalar::f16_to_f32` / `scalar::row_dot_f16`。
//! NaN 只要求两侧同为 NaN（硬件与标量生成 NaN payload 的口径不同）；其余位模式必须
//! `f32::to_bits()` 完全一致。
use super::*;

fn assert_same_bits(got: f32, want: f32, what: &str) {
    assert_eq!(
        got.to_bits(),
        want.to_bits(),
        "{what}: got={got} ({:#010x}) want={want} ({:#08x})",
        got.to_bits(),
        want.to_bits()
    );
}

fn assert_same_value(got: f32, want: f32, what: &str) {
    if got.is_nan() || want.is_nan() {
        assert!(
            got.is_nan() && want.is_nan(),
            "{what}: got={got} want={want}"
        );
    } else {
        assert_same_bits(got, want, what);
    }
}

/// 穷举全部 65,536 个 binary16 位模式：F16C 转换与标量解码逐位一致（NaN 同判）。
#[test]
fn f16_conversion_exhaustive_all_bit_patterns() {
    if !avx2() {
        return;
    }
    for h in 0u16..=u16::MAX {
        // SAFETY: F16C 已由 `avx2()` 统一检测。
        let fast = unsafe { imp::f16_to_f32(h) };
        let slow = scalar::f16_to_f32(h);
        let is_nan = (h & 0x7C00) == 0x7C00 && (h & 0x03FF) != 0;
        if is_nan {
            assert!(
                fast.is_nan() && slow.is_nan(),
                "f16 NaN pattern {h:#06x}: fast={fast} slow={slow}"
            );
        } else {
            assert_same_bits(fast, slow, &format!("f16 pattern {h:#06x}"));
        }
    }
}

/// 把每个 binary16 位模式轮流放进 16 车道向量的不同车道，覆盖 `_mm256_cvtph_ps`
/// 的两半、FMA 与横向求和；非活跃车道用 +0.0，不污染结果。
#[test]
fn f16_row_dot_exhaustive_all_bit_patterns() {
    if !avx2() {
        return;
    }
    let mut h = [0u16; 16];
    let mut x = [0.0f32; 16];
    for pattern in 0u16..=u16::MAX {
        let lane = (pattern as usize) % 16;
        h.fill(0);
        x.fill(0.0);
        h[lane] = pattern;
        x[lane] = 1.0;
        // SAFETY: 等长 16 元素切片，AVX2/FMA/F16C 已检测。
        let fast = unsafe { imp::row_dot_f16(&h, &x) };
        // SAFETY: 同上，标量路径只读等长切片。
        let slow = unsafe { scalar::row_dot_f16(&h, &x) };
        let is_nan = (pattern & 0x7C00) == 0x7C00 && (pattern & 0x03FF) != 0;
        if is_nan {
            assert!(
                fast.is_nan() && slow.is_nan(),
                "f16 row NaN pattern {pattern:#06x}: fast={fast} slow={slow}"
            );
        } else {
            assert_same_value(fast, slow, &format!("f16 row pattern {pattern:#06x}"));
        }
    }
}

/// 确定性 SplitMix64：固定种子，失败可复现。
struct SplitMix64(u64);

impl SplitMix64 {
    fn next(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        z ^ (z >> 31)
    }
}

/// 随机位模式差分：长度覆盖 0/16/17/64/65/128/129/257 等边界，权重为任意
/// binary16 位模式，激活取可精确表示的二进制小数；固定种子可复现。
#[test]
fn f16_random_bit_patterns_reproducible() {
    if !avx2() {
        return;
    }
    const XS: [f32; 8] = [0.0, -0.0, 0.5, -0.5, 1.0, -1.0, 2.0, -2.0];
    let mut rng = SplitMix64(0xF16C_5EED_1234_ABCD);
    for case in 0..512usize {
        let len = match case % 17 {
            0 => 0,
            1 => 16,
            2 => 17,
            3 => 64,
            4 => 65,
            5 => 128,
            6 => 129,
            7 => 257,
            _ => (rng.next() % 258) as usize,
        };
        let h: Vec<u16> = (0..len).map(|_| rng.next() as u16).collect();
        let x: Vec<f32> = (0..len)
            .map(|_| XS[(rng.next() as usize) % XS.len()])
            .collect();
        // SAFETY: 等长切片，AVX2/FMA/F16C 已检测。
        let fast = unsafe { imp::row_dot_f16(&h, &x) };
        // SAFETY: 同上。
        let slow = unsafe { scalar::row_dot_f16(&h, &x) };
        let scale: f32 = h
            .iter()
            .zip(&x)
            .map(|(&w, &a)| scalar::f16_to_f32(w).abs() * a.abs())
            .sum();
        if fast.is_nan() || slow.is_nan() {
            assert!(
                fast.is_nan() && slow.is_nan(),
                "random case {case} len={len}: fast={fast} slow={slow}"
            );
        } else if fast.is_infinite() || slow.is_infinite() {
            assert_same_bits(fast, slow, &format!("random case {case} len={len} inf"));
        } else {
            let tolerance = 1e-3 * (1.0 + scale);
            assert!(
                (fast - slow).abs() <= tolerance,
                "random case {case} len={len}: fast={fast} slow={slow} tol={tolerance}"
            );
        }
    }
}
