//! `GaugeRule::check` 的 `setScale` 分支与 Lean `WSPGaugeScaleCheck.ScaleGate` 共用一张表。
//!
//! Lean 侧把两条前提拆开：结构（层存在、`row < rows`）与位模式（`F32Bits.checkScale`）；
//! 这里用同一个 `Net` 走 `GaugeRule::check`，逐条断言接受/拒绝，防止两边口径漂移。

use trit_wspace::Net;
use trit_wspace::gauge::GaugeRule;

/// `(bits, check 应当接受)`，与 `lean/TritFormal/WSPGaugeScaleCheck.lean` 的 `gate_*` 引理一一对应。
const CASES: &[(u32, bool)] = &[
    (0x3F80_0000, true),  // 1.0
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
    (0xFFFF_FFFF, false), // 全 1 位模式
];

fn scale(value: f32) -> GaugeRule {
    GaugeRule::SetScale {
        layer: 0,
        row: 0,
        value,
    }
}

#[test]
fn set_scale_rule_check_matches_lean_table() {
    let net = Net::zeros(&[2, 2, 2]).expect("两层 2×2");
    for &(bits, expected) in CASES {
        let rule = scale(f32::from_bits(bits));
        assert_eq!(rule.check(&net).is_ok(), expected, "bits = {bits:#010x}");
    }
}

/// 结构前提独立于位模式：行号 / 层号越界一律拒绝，合法行接受。
#[test]
fn set_scale_check_rejects_out_of_bounds() {
    let net = Net::zeros(&[2, 2, 2]).expect("两层 2×2");
    let at = |layer, row| GaugeRule::SetScale {
        layer,
        row,
        value: 1.0,
    };
    assert!(at(0, 0).check(&net).is_ok());
    assert!(at(0, 1).check(&net).is_ok());
    assert!(at(0, 2).check(&net).is_err());
    assert!(at(9, 0).check(&net).is_err());
}

/// `seq` 的第二条要在第一条执行后的网上检查：第一条合法不影响第二条的位模式判定。
#[test]
fn seq_scales_check_each_step() {
    let net = Net::zeros(&[2, 2, 2]).expect("两层 2×2");
    let seq = |second: f32| GaugeRule::Seq {
        first: Box::new(scale(0.5)),
        second: Box::new(scale(second)),
    };
    assert!(seq(2.0).check(&net).is_ok());
    assert!(seq(f32::from_bits(0x8000_0000)).check(&net).is_err());
    assert!(seq(f32::NAN).check(&net).is_err());
}
