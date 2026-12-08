//! 256 位整数的算术测试：它只服务系数界，错一位就会把证成说错。

use super::*;

#[test]
fn small_values_round_trip() {
    assert_eq!(Wide::from_u128(u128::MAX).to_u128(), Some(u128::MAX));
    assert_eq!(Wide::from_u128(0).to_u128(), Some(0));
    assert_eq!(Wide::from_u128(1u128 << 100).to_u128(), Some(1u128 << 100));
}

#[test]
fn multiply_by_a_small_factor() {
    assert_eq!(Wide::ONE.checked_mul_u64(6), Some(Wide::from_u128(6)));
    let shifted = Wide::from_u128(1u128 << 63).checked_mul_u64(4);
    assert_eq!(shifted.and_then(Wide::to_u128), Some(1u128 << 65));
}

#[test]
fn multiply_two_large_values() {
    // 2^61 × 2^61 = 2^122，用 u128 对答案。
    let a = Wide::from_u128(1u128 << 61);
    assert_eq!(a.checked_mul(a).and_then(Wide::to_u128), Some(1u128 << 122));
}

#[test]
fn multiply_past_u128_and_stay_representable() {
    let a = Wide::from_u128(1u128 << 61);
    let square = a.checked_mul(a).expect("2^122");
    let cube = square.checked_mul(a).expect("2^183");
    assert_eq!(cube.to_u128(), None);
    assert_eq!(cube.bits(), 184);
    // 2^244 还在 256 位里，2^305 就出去了。
    let fourth = cube.checked_mul(a).expect("2^244");
    assert!(fourth.checked_mul(a).is_none());
}

#[test]
fn larger_values_order_higher() {
    let small = Wide::ONE;
    let big = Wide::from_u128(1u128 << 127);
    assert!(big > small);
    assert!(big.checked_mul_u64(2).expect("2^128") > big);
}

#[test]
fn large_values_report_magnitude() {
    let big = Wide::from_u128(1u128 << 127)
        .checked_mul_u64(2)
        .expect("2^128");
    assert!(big.to_string().starts_with("约 "), "{big}");
    // 两位有效数字：2^128 ≈ 3.4e38。
    assert_eq!(big.to_string(), "约 3.4e38");
}

#[test]
fn distinct_magnitudes_stay_distinguishable() {
    // 多模的界和乘积都在 1e55 附近，两位有效数字要够把它们分开。
    let bound = Wide::from_u128(3)
        .checked_pow(114)
        .expect("3^114")
        .checked_mul_u64(2)
        .expect("2·3^114");
    let product = [
        2305843009213693951u64,
        2305843009213693953,
        2305843009213693955,
    ]
    .iter()
    .try_fold(Wide::ONE, |acc, &m| acc.checked_mul_u64(m))
    .expect("三模乘积");
    assert!(bound < product);
    assert_ne!(bound.to_string(), product.to_string());
}

#[test]
fn small_values_print_exactly() {
    assert_eq!(Wide::from_u128(42).to_string(), "42");
    assert_eq!(Wide::from_u128(0).to_string(), "0");
}

#[test]
fn squaring_the_top_limb_overflows() {
    // 2^128 只有第 3 段非零，平方要 2^256——正好越过。这一项不进 `out`，只能靠越界预检拦。
    let top = Wide([0, 0, 1, 0]);
    assert!(top.checked_mul(top).is_none());
}

#[test]
fn adding_past_the_top_limb_is_none() {
    // 最高位是 2^255，加自己就正好越过 256 位。
    let top = Wide([0, 0, 0, 1u64 << 63]);
    assert!(top.checked_add(top).is_none());
}
