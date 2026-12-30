//! 残差层上的结构 gauge：语义反例 + 规则级守卫。
//!
//! 残差层的输出是 `sign(act(x) + x)`；`NegateRow` 只把 `act` 那一行翻号，跳连通道
//! `x` 不动，所以 `Safe` / `SafeChecked` 在残差层上不够用（Lean 侧对应
//! `TritFormal.WSP.SkipConn.skip_negate_row_breaks`，1×1 版本在
//! `tests/residual_gauge.rs`）。本文件用 2×2 复核同一件事，并钉住
//! `GaugeRule::check` / `apply` 对残差层的拒绝：结构规则只能在无跳连的相邻两层上
//! 发行，`SetScale` 不受限制。

use trit_wspace::gauge::GaugeRule;
use trit_wspace::{Layer, Net, Trit};

fn net() -> Net {
    let l0 = Layer::with_scales(2, 2, &[1, 0, 0, 1], &[1, 0], vec![1.0, 1.0])
        .expect("2×2")
        .residual();
    let l1 = Layer::with_scales(2, 2, &[1, 1, 1, -1], &[0, 0], vec![1.0, 1.0]).expect("2×2");
    Net::new(vec![l0, l1]).expect("两层")
}

/// 手工写出 `NegateRow { layer: 0, row: 0 }` 应该得到的那张网（规则现在拒绝执行，
/// 所以只能直接构造），用来证明这条规则在残差层上确实改变前向。
fn negated_by_hand() -> Net {
    let l0 = Layer::with_scales(2, 2, &[-1, 0, 0, 1], &[-1, 0], vec![1.0, 1.0])
        .expect("2×2")
        .residual();
    let l1 = Layer::with_scales(2, 2, &[-1, 1, -1, -1], &[0, 0], vec![1.0, 1.0]).expect("2×2");
    Net::new(vec![l0, l1]).expect("两层")
}

#[test]
fn negate_row_on_residual_layer_changes_forward() {
    let x = vec![Trit::Pos, Trit::Pos];
    assert_ne!(
        net().forward(&x).expect("前向"),
        negated_by_hand().forward(&x).expect("前向"),
        "残差层上的 NegateRow 竟然保前向"
    );
}

#[test]
fn negate_row_on_residual_target_is_rejected() {
    let base = net();
    let rule = GaugeRule::NegateRow { layer: 0, row: 0 };
    assert!(rule.check(&base).is_err(), "残差目标层必须被拒绝");

    let mut transformed = base.clone();
    assert!(rule.apply(&mut transformed).is_err(), "apply 也必须拒绝");
    assert_eq!(transformed, base, "失败的 apply 不能改网络");
}

#[test]
fn negate_row_into_residual_next_layer_is_rejected() {
    // 第 0 层普通、第 1 层残差：取反会在残差层之前翻一个通道，同样破坏跳连。
    let l0 = Layer::with_scales(2, 2, &[1, 0, 0, 1], &[0, 0], vec![1.0, 1.0]).expect("2×2");
    let l1 = Layer::with_scales(2, 2, &[1, 1, 1, -1], &[0, 0], vec![1.0, 1.0])
        .expect("2×2")
        .residual();
    let net = Net::new(vec![l0, l1]).expect("两层");
    let rule = GaugeRule::NegateRow { layer: 0, row: 1 };
    assert!(rule.check(&net).is_err(), "残差下游层必须被拒绝");
}

#[test]
fn swap_adjacent_row_on_residual_layer_is_rejected() {
    let rule = GaugeRule::SwapAdjacentRow { layer: 0, row: 0 };
    assert!(GaugeRule::SwapAdjacent { layer: 0 }.check(&net()).is_err());
    assert!(rule.check(&net()).is_err());
}

#[test]
fn set_scale_on_residual_layer_still_allowed() {
    // scale 不参与三值前向，残差层上改 scale 仍然合法。
    let mut transformed = net();
    let before = transformed.forward(&[Trit::Pos, Trit::Pos]).expect("前向");
    GaugeRule::SetScale {
        layer: 1,
        row: 0,
        value: 2.0,
    }
    .apply(&mut transformed)
    .expect("残差层改 scale 应允许");
    assert_eq!(
        transformed.forward(&[Trit::Pos, Trit::Pos]).expect("前向"),
        before
    );
}
