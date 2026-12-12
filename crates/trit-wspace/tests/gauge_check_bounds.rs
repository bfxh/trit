//! Lean `GaugeRule.Safe` 与 Rust `GaugeRule::check` 的行列边界差锚点。
//!
//! Lean 侧 `WSPGaugeRuleCheck` 用 `SafeChecked` 补上这些边界；这里用同一组
//! 形状的 `Net` 断言 Rust `check` 的接受/拒绝，防止两边口径漂移。

use trit_wspace::Net;
use trit_wspace::gauge::GaugeRule;

#[test]
fn swap_adjacent_check_needs_two_rows_and_cols() {
    // Lean `Safe` 接受 1×1 上的 SwapAdjacent；Rust `check` 必须拒绝。
    let one = Net::zeros(&[1, 1, 1]).unwrap();
    assert!(GaugeRule::SwapAdjacent { layer: 0 }.check(&one).is_err());
    assert!(
        GaugeRule::SwapAdjacentRow { layer: 0, row: 0 }
            .check(&one)
            .is_err()
    );
    assert!(
        GaugeRule::NegateRow { layer: 0, row: 0 }
            .check(&one)
            .is_ok()
    );

    let two = Net::zeros(&[2, 2, 2]).unwrap();
    assert!(GaugeRule::SwapAdjacent { layer: 0 }.check(&two).is_ok());
    assert!(
        GaugeRule::SwapAdjacentRow { layer: 0, row: 0 }
            .check(&two)
            .is_ok()
    );
    assert!(
        GaugeRule::SwapAdjacentRow { layer: 0, row: 1 }
            .check(&two)
            .is_err()
    );
}
