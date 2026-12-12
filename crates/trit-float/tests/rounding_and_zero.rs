//! 回归测试：极小指数加零恒等与 HalfAway 在 3k+0.5 平局时的远离零舍入。

use trit_float::{RoundMode, TritFloat};

#[test]
fn adding_zero_preserves_tiny_negative_exponent_values() {
    let tiny = TritFloat::new(1, -77, 20);
    let zero = TritFloat::zero(20);
    assert_eq!(tiny + zero, tiny);
    assert_eq!(zero + tiny, tiny);

    let smaller = TritFloat::from_f64(1e-40, 20).expect("有限值");
    assert!(!smaller.is_zero());
    assert_eq!(smaller + zero, smaller);
    assert_eq!(zero + smaller, smaller);
}

#[test]
fn half_away_breaks_ties_away_from_zero_even_at_multiples_of_three() {
    // p=2 网格上 3.5 是 3 (1*3^1) 与 4 (4*3^0) 的平局；HalfAway 必须取远离零的 4。
    let pos = TritFloat::from_f64_with(3.5, 2, RoundMode::HalfAway).expect("有限值");
    assert!((pos.to_f64() - 4.0).abs() < 1e-12, "got {}", pos.to_f64());

    let neg = TritFloat::from_f64_with(-3.5, 2, RoundMode::HalfAway).expect("有限值");
    assert!((neg.to_f64() + 4.0).abs() < 1e-12, "got {}", neg.to_f64());

    // p=3 网格上 6.5 / 9.5 / 12.5 同理
    for v in [6.5, 9.5, 12.5] {
        let rounded = TritFloat::from_f64_with(v, 3, RoundMode::HalfAway).expect("有限值");
        assert!(
            (rounded.to_f64() - (v + 0.5)).abs() < 1e-12,
            "v={v} got {}",
            rounded.to_f64()
        );
    }
}
