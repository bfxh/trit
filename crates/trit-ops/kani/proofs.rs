//! `trit-ops` 的 Kani harness。
//!
//! Kani 0.68 对 SIMD 浮点指令的支持有限：
//! - `_mm256_fmadd_ps`（`simd_fma`）与 `_mm256_cvtph_ps`（`simd_cast`）未建模，
//!   所以 `row_dot_f32` / `row_dot_f16` / `row_dot_q4` 的完整函数无法过 Kani；
//! - `row_dot_mask` 的掩码查表会把任意位模式带入 `_mm256_sub_ps`，CBMC 的浮点
//!   溢出检查无法证明安全，因此非空掩码路径由 `tests_precision.rs` 的真机位精确
//!   穷举护栏覆盖；本文件只证明 Kani 能闭合的部分（查表、hsum 顺序、空/零掩码、
//!   短行 `row_dot_f32` 尾路径与 `quantize_act_q8` 输入校验）。
use super::{MASK_LUT, imp, scalar};
use std::arch::x86_64::_mm256_setr_ps;

/// 8 位掩码表在全部 256×8 个 `(byte, lane)` 上严格等于逐位公式：`bit=1 -> -1`，否则 `0`。
#[kani::proof]
fn mask_lut_matches_bits() {
    let b: u8 = kani::any();
    let k: usize = kani::any();
    kani::assume(k < 8);
    let got = MASK_LUT[b as usize][k];
    let want = if ((b >> k) & 1) == 1 { -1i32 } else { 0 };
    assert_eq!(got, want);
}

/// `hsum` 的归约顺序：`((0+4)+(1+5))+((2+6)+(3+7))`，用互异 2 的幂精确核对。
#[kani::proof]
fn hsum_concrete_lane_order() {
    let v = unsafe { _mm256_setr_ps(1.0, 2.0, 4.0, 8.0, 16.0, 32.0, 64.0, 128.0) };
    let got = unsafe { imp::hsum(v) };
    let want = ((1.0f32 + 16.0) + (2.0 + 32.0)) + ((4.0 + 64.0) + (8.0 + 128.0));
    assert_eq!(got.to_bits(), want.to_bits());
}

const X64: [f32; 64] = [
    1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 1.0, 2.0, 3.0,
    4.0, 5.0, 6.0, 7.0, 8.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0,
    7.0, 8.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 1.0,
    2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0,
];

/// 空行与全零掩码：`row_dot_mask` / `row_dot_mask2` 都返回 +0.0（含符号位）。
#[kani::proof]
fn row_dot_mask_empty_and_zero() {
    let empty = unsafe { imp::row_dot_mask(&[], &[], &[]) };
    assert_eq!(empty.to_bits(), 0.0f32.to_bits());
    let (a, b) = unsafe { imp::row_dot_mask2(&[], &[], &[], &[], &[]) };
    assert_eq!(a.to_bits(), 0.0f32.to_bits());
    assert_eq!(b.to_bits(), 0.0f32.to_bits());

    let zero = unsafe { imp::row_dot_mask(&[0], &[0], &X64) };
    assert_eq!(zero.to_bits(), 0.0f32.to_bits());
    let (a, b) = unsafe { imp::row_dot_mask2(&[0], &[0], &[0], &[0], &X64) };
    assert_eq!(a.to_bits(), 0.0f32.to_bits());
    assert_eq!(b.to_bits(), 0.0f32.to_bits());
}

const W31: [f32; 31] = [
    1.0, 2.0, -1.0, 3.0, -2.0, 0.5, 4.0, -3.0, 1.0, 2.0, -1.0, 3.0, -2.0, 0.5, 4.0, -3.0, 1.0, 2.0,
    -1.0, 3.0, -2.0, 0.5, 4.0, -3.0, 1.0, 2.0, -1.0, 3.0, -2.0, 0.5, 4.0,
];
const Y31: [f32; 31] = [
    1.0, 1.0, 2.0, -1.0, 2.0, 4.0, 0.5, -2.0, 1.0, 1.0, 2.0, -1.0, 2.0, 4.0, 0.5, -2.0, 1.0, 1.0,
    2.0, -1.0, 2.0, 4.0, 0.5, -2.0, 1.0, 1.0, 2.0, -1.0, 2.0, 4.0, 0.5,
];

/// `row_dot_f32` 只走尾路径（n < 32，不触碰 Kani 未建模的 FMA）时的边界长度：
/// 0 / 1 / 7 / 15 / 16 / 17 / 31，和标量基线逐位一致。
#[kani::proof]
fn row_dot_f32_tail_lengths() {
    macro_rules! chk {
        ($n:expr) => {{
            let n = $n;
            let a = unsafe { imp::row_dot_f32(&W31[..n], &Y31[..n]) };
            let b = unsafe { scalar::row_dot_f32(&W31[..n], &Y31[..n]) };
            assert_eq!(a.to_bits(), b.to_bits());
        }};
    }
    chk!(0usize);
    chk!(1usize);
    chk!(7usize);
    chk!(15usize);
    chk!(16usize);
    chk!(17usize);
    chk!(31usize);
}

/// 短行尾路径上的特殊值：NaN / ±Inf / MAX / MIN_POSITIVE / subnormal / Inf*0。
#[kani::proof]
fn row_dot_f32_special_tail() {
    let one = |wv: f32, xv: f32| -> f32 {
        let r = unsafe { imp::row_dot_f32(&[wv], &[xv]) };
        let s = unsafe { scalar::row_dot_f32(&[wv], &[xv]) };
        assert_eq!(r.to_bits(), s.to_bits());
        r
    };
    assert!(one(f32::NAN, 1.0).is_nan());
    assert_eq!(one(f32::INFINITY, 2.0).to_bits(), f32::INFINITY.to_bits());
    assert_eq!(
        one(f32::NEG_INFINITY, 2.0).to_bits(),
        f32::NEG_INFINITY.to_bits()
    );
    assert_eq!(one(f32::MAX, 2.0).to_bits(), f32::INFINITY.to_bits());
    assert_eq!(
        one(f32::MIN_POSITIVE, 1.0).to_bits(),
        f32::MIN_POSITIVE.to_bits()
    );
    assert_eq!(one(f32::from_bits(1), 1.0).to_bits(), 1u32);

    let mut w = [1.0f32; 31];
    let x = [1.0f32; 31];
    w[30] = f32::NAN;
    assert!(unsafe { imp::row_dot_f32(&w, &x) }.is_nan());

    let mut w = [0.0f32; 31];
    w[0] = f32::INFINITY;
    w[8] = f32::NEG_INFINITY;
    assert!(unsafe { imp::row_dot_f32(&w, &x) }.is_nan());

    let w = [f32::INFINITY; 31];
    let zeros = [0.0f32; 31];
    assert!(unsafe { imp::row_dot_f32(&w, &zeros) }.is_nan());
}

/// `quantize_act_q8`：任意 `u32` 位模式只要非有限，32 元素块必在 index=0 报 `NonFinite`。
#[kani::proof]
fn quantize_rejects_nonfinite_all_bits() {
    use super::{ActQuantError, quantize_act_q8};
    let bits: u32 = kani::any();
    let v = f32::from_bits(bits);
    kani::assume(!v.is_finite());
    let arr = [v; 32];
    match quantize_act_q8(&arr) {
        Err(ActQuantError::NonFinite { index: 0, .. }) => {}
        _ => panic!("non-finite input must be rejected at index 0"),
    }
}

/// `quantize_act_q8`：典型非 32 倍数长度报 `NotAligned { len }`。
#[kani::proof]
fn quantize_rejects_unaligned() {
    use super::{ActQuantError, quantize_act_q8};
    macro_rules! chk {
        ($n:expr) => {{
            let arr = [0.0f32; $n];
            match quantize_act_q8(&arr) {
                Err(ActQuantError::NotAligned { len }) => assert_eq!(len, $n),
                _ => panic!("unaligned input must be rejected"),
            }
        }};
    }
    chk!(1usize);
    chk!(31usize);
    chk!(33usize);
    chk!(63usize);
    chk!(65usize);
}
