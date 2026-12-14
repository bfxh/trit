//! 跳连（`Layer::resid`）与 gauge 规则的最小反例：同一张 2 层 1×1 网，
//! 无跳连时「第 0 层整行取反 + 第 1 层整列取反」保持前向，开跳连后不再保持。
//!
//! Lean 侧对应 `TritFormal.WSP.SkipConn` 的 `plain_negate_row_invariant` /
//! `skip_negate_row_breaks` / `skip_single_row_abstains`，两边用同一组数字：
//! 第 0 层权重 -1 → +1（取反），第 1 层 +1 → -1（取反），输入 +1。
//!
//! 这条反例说明 `gauge::normalize_rules` 对残差层直接报错是必要的：取反/换位在
//! 跳连下会改变函数，不是实现偷懒。

use trit_wspace::{Layer, Net, Trit, gauge};

fn layer1(w: Trit) -> Layer {
    Layer::new(1, 1, &[w.to_i8()], &[0]).expect("1x1 layer 应可构造")
}

fn two_layer(skip: bool, w0: Trit, w1: Trit) -> Net {
    let first = if skip {
        layer1(w0).residual()
    } else {
        layer1(w0)
    };
    Net::new(vec![first, layer1(w1)]).expect("两层 1x1 网应可构造")
}

#[test]
fn skip_single_row_abstains() {
    // 单行跳连的最小往返：act = -1、输入 +1，sign(-1 + 1) = 0。
    let net = Net::new(vec![layer1(Trit::Neg).residual()]).expect("单层网");
    assert_eq!(net.forward(&[Trit::Pos]).unwrap(), vec![Trit::Zero]);
}

#[test]
fn plain_negate_row_is_gauge() {
    let orig = two_layer(false, Trit::Neg, Trit::Pos);
    let flipped = two_layer(false, Trit::Pos, Trit::Neg);
    assert_eq!(orig.forward(&[Trit::Pos]).unwrap(), vec![Trit::Neg]);
    assert_eq!(flipped.forward(&[Trit::Pos]).unwrap(), vec![Trit::Neg]);
}

#[test]
fn skip_breaks_negate_row() {
    let orig = two_layer(true, Trit::Neg, Trit::Pos);
    let flipped = two_layer(true, Trit::Pos, Trit::Neg);

    // 原网：-1 + 1 弃权 → 第二层收到 0 → 输出 0。
    assert_eq!(orig.forward(&[Trit::Pos]).unwrap(), vec![Trit::Zero]);
    // 取反后：+1 + 1 = +2 → 第二层 -1 → 输出 -1。
    assert_eq!(flipped.forward(&[Trit::Pos]).unwrap(), vec![Trit::Neg]);
    assert_ne!(
        orig.forward(&[Trit::Pos]).unwrap(),
        flipped.forward(&[Trit::Pos]).unwrap(),
        "跳连下取反不应保持前向"
    );
}

#[test]
fn normalize_rules_rejects_residual_layers() {
    let net = two_layer(true, Trit::Neg, Trit::Pos);
    assert!(
        gauge::normalize_rules(&net).is_err(),
        "残差层必须被 normalize_rules 拒绝"
    );
}
