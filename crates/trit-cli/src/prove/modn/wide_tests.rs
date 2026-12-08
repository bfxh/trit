//! 320 位整数的算术测试：它只服务系数界，错一位就会把证成说错。

use super::*;

#[test]
fn small_values_round_trip() {
    assert_eq!(Wide::from_u128(u128::MAX).to_u128(), Some(u128::MAX));
    assert_eq!(Wide::from_u128(1u128 << 100).to_u128(), Some(1u128 << 100));
    assert_eq!(Wide::from_u128(0).to_string(), "0");
}

#[test]
fn multiply_by_a_small_factor() {
    assert_eq!(Wide::ONE.checked_mul_u64(6), Some(Wide::from_u128(6)));
    let shifted = Wide::from_u128(1u128 << 63).checked_mul_u64(4);
    assert_eq!(shifted.and_then(Wide::to_u128), Some(1u128 << 65));
    // 2^61 × 2^61 = 2^122，两段都非零，用 u128 对答案。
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
    // 五段 = 320 位：2^244、2^305 都在里面，2^366 才出去。
    let fourth = cube.checked_mul(a).expect("2^244");
    let fifth = fourth.checked_mul(a).expect("2^305");
    assert!(fifth.checked_mul(a).is_none());
}

#[test]
fn larger_values_order_higher() {
    let small = Wide::ONE;
    let big = Wide::from_u128(1u128 << 127);
    assert!(big > small);
    assert!(big.checked_mul_u64(2).expect("2^128") > big);
}

#[test]
fn magnitude_reads_the_top_limb_first() {
    // 低位段非零、高位段也非零：量级必须按高位段算。按低位读会把 1e55 说成 1e19。
    let value = Wide([3, 7, 1, 0, 0]);
    assert_eq!(value.to_string(), "约 3.4e38");
    assert_eq!(Wide::from_u128(42).to_string(), "42");
}

#[test]
fn distinct_magnitudes_stay_distinguishable() {
    // 五模的界和乘积都在 1e91 附近，两位有效数字要够把它们分开。
    let bound = Wide::from_u128(3)
        .checked_pow(191)
        .expect("3^191")
        .checked_mul_u64(2)
        .expect("2·3^191");
    let five = [
        2305843009213693951u64,
        2305843009213693953,
        2305843009213693955,
        2305843009213693967,
        2305843009213693973,
    ];
    let product = five
        .iter()
        .try_fold(Wide::ONE, |acc, &m| acc.checked_mul_u64(m))
        .expect("五模乘积");
    assert!(bound < product);
    assert_ne!(bound.to_string(), product.to_string());
}

#[test]
fn crossing_the_top_limb_is_none() {
    // 2^128 × 2^192 = 2^320：这一项不进 `out`（第 2 段只乘到第 4 段），丢了进位也看不出来，
    // 只能靠越界预检拦。预检放宽一位，结果就静默变成 0。
    let left = Wide([0, 0, 1, 0, 0]);
    let right = Wide([0, 0, 0, 1, 0]);
    assert!(left.checked_mul(right).is_none());
}

#[test]
fn adding_past_the_top_limb_is_none() {
    // 最高位是 2^319，加自己就正好越过 320 位。
    let top = Wide([0, 0, 0, 0, 1u64 << 63]);
    assert!(top.checked_add(top).is_none());
}
