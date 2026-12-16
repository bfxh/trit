//! 系数界和模数的比较：够小才算整数恒等。

use super::super::super::source::parse_source;
use super::*;

#[test]
fn a_degree_thirty_pair_fits_a_single_modulus() {
    let left = parse_source("(x+y+z)^30").expect("左侧");
    let right = parse_source("(z+y+x)^30").expect("右侧");
    let bound = integer_bound(&left, &right, 2305843009213693951).expect("界应小于 2^61-1");
    assert_eq!(bound, 2 * 3u128.pow(30));
}

#[test]
fn a_degree_forty_pair_is_past_the_modulus() {
    let left = parse_source("(x+y+z)^40").expect("左侧");
    let right = parse_source("(z+y+x)^40").expect("右侧");
    assert!(integer_bound(&left, &right, 2305843009213693951).is_none());
}

#[test]
fn an_equal_pair_still_pays_double() {
    // 两侧同式时真正的差是零，但界不利用这一点：保守，不夸大结论。
    let left = parse_source("(x+1)^10").expect("左侧");
    let right = parse_source("(x+1)^10").expect("右侧");
    assert_eq!(integer_bound(&left, &right, 1u64 << 11), None);
    assert_eq!(integer_bound(&left, &right, (1 << 11) + 1), Some(1 << 11));
}
