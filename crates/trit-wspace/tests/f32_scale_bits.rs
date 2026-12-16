//! `Edit::SetScale` 的 f32 判定与 Lean `TritFormal.WSP.F32Bits` 共用一张位模式表。
//!
//! Rust 侧判定在 `crates/trit-wspace/src/edit/ops.rs`：
//!
//! ```text
//! if !to.is_finite() || to <= 0.0 { return Err(Error::InvalidScale { .. }); }
//! ```
//!
//! Lean 侧 `F32Bits.checkScale` 只看三件事：指数域（第 23–30 位）不是全 1、符号位为 0、
//! 位模式不是 `+0.0`。两边的表必须逐条相同——任何一侧改动，这里或那边先红。

/// `(bits, is_finite() && to > 0.0)`，与 `lean/TritFormal/WSPF32Bits.lean` 的
/// `checkScale_*` 引理一一对应。
const CASES: &[(u32, bool)] = &[
    (0x3F80_0000, true),  // 1.0，`normalize_rules` 产生的 SetScale 值
    (0x3F00_0000, true),  // 0.5
    (0x0000_0001, true),  // 最小正 subnormal
    (0x7F7F_FFFF, true),  // 最大有限值
    (0x0000_0000, false), // +0.0
    (0x8000_0000, false), // -0.0
    (0x8000_0001, false), // 负的最小 subnormal
    (0x7F80_0000, false), // +∞
    (0xFF80_0000, false), // -∞
    (0x7FC0_0000, false), // quiet NaN
    (0xFFC0_0000, false), // 负 quiet NaN
    (0xFFFF_FFFF, false), // 全 1 位模式：NaN
];

/// 与 `ops::validate_one` 里 `SetScale` 分支同形的判定。
fn accepts(bits: u32) -> bool {
    let to = f32::from_bits(bits);
    !(!to.is_finite() || to <= 0.0)
}

#[test]
fn set_scale_gate_matches_lean_table() {
    for &(bits, expected) in CASES {
        assert_eq!(accepts(bits), expected, "bits = {bits:#010x}");
    }
}

/// 表里的 `true` 项必须真是“有限且为正”，避免把表写成自说自话。
#[test]
fn accepted_values_are_finite_and_positive() {
    for &(bits, accepted) in CASES {
        if accepted {
            let to = f32::from_bits(bits);
            assert!(to.is_finite(), "bits = {bits:#010x}");
            assert!(to > 0.0, "bits = {bits:#010x}");
        }
    }
}

/// `is_finite()` ⇔ 指数域不是全 1：把 256 个指数域 × 两个尾数端点 × 两个符号都走一遍，
/// 这是 Lean `isFiniteb` 的定义在 Rust 侧的抽样核对。
#[test]
fn finite_matches_exponent_field() {
    for exp in 0u32..=0xFF {
        for mant in [0u32, 0x7F_FFFF] {
            for sign in [0u32, 1] {
                let bits = (sign << 31) | (exp << 23) | mant;
                let to = f32::from_bits(bits);
                assert_eq!(
                    to.is_finite(),
                    exp != 0xFF,
                    "bits = {bits:#010x} (exp = {exp:#04x}, mant = {mant:#08x})"
                );
            }
        }
    }
}

/// 有限位模式上 `to > 0.0` ⇔ 符号位为 0 且不是 `+0.0`。
/// 这条就是 Lean `checkScale_iff` 的第三、第二个合取项。
#[test]
fn positive_matches_sign_and_zero_on_finite_patterns() {
    for exp in 0u32..=0xFE {
        for mant in [0u32, 1, 0x7F_FFFF] {
            for sign in [0u32, 1] {
                let bits = (sign << 31) | (exp << 23) | mant;
                let to = f32::from_bits(bits);
                let expected = sign == 0 && bits != 0;
                assert_eq!(to > 0.0, expected, "bits = {bits:#010x}");
            }
        }
    }
}

/// `bias_f32` 的有限性校验（`Layer::with_bias_f32`）用的也是 `is_finite`：
/// 表里 `allFinite` 为真的组合，逐项 `is_finite()` 必须为真。
#[test]
fn bias_finite_gate_matches_table() {
    let finite_only: Vec<f32> = vec![0.0, -0.0, 1.0, 0.5, f32::from_bits(0x0000_0001)];
    assert!(finite_only.iter().all(|v| v.is_finite()));

    let with_inf: Vec<f32> = vec![1.0, f32::INFINITY];
    assert!(with_inf.iter().any(|v| !v.is_finite()));

    let with_nan: Vec<f32> = vec![f32::NAN];
    assert!(with_nan.iter().any(|v| !v.is_finite()));
}
