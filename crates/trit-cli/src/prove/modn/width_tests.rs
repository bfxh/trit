//! 系数界的单元测试：估的是上界，估松只是升级不了，不会错。

use super::super::super::source::parse_source;
use super::*;

fn l1_of(src: &str) -> Option<u128> {
    l1(&parse_source(src).expect("测试表达式应能解析"))
}

#[test]
fn a_variable_weighs_one() {
    assert_eq!(l1_of("x"), Some(1));
}

#[test]
fn a_constant_weighs_its_magnitude() {
    assert_eq!(l1_of("-7"), Some(7));
}

#[test]
fn a_sum_weighs_its_parts() {
    assert_eq!(l1_of("x+y+z"), Some(3));
}

#[test]
fn a_power_multiplies_the_weight() {
    assert_eq!(l1_of("(x+y+z)^3"), Some(27));
}

#[test]
fn a_binomial_weights_by_pascal() {
    assert_eq!(l1_of("(x+1)^4"), Some(16));
}

#[test]
fn a_division_weights_as_a_product() {
    // `Div` 在界里按乘算：宁可估松，只丢升级机会，不会放过错。
    assert_eq!(l1_of("1/(x+1)"), Some(2));
}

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
