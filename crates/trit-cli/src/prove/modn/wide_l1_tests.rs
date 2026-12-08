//! `l1` 的系数范数测试：估的是上界，估松只是升级不了，不会错。

use super::super::super::source::parse_source;
use super::*;

fn l1_of(src: &str) -> Option<Wide> {
    l1(&parse_source(src).expect("测试表达式应能解析"))
}

fn n(value: u128) -> Option<Wide> {
    Some(Wide::from_u128(value))
}

#[test]
fn a_variable_weighs_one() {
    assert_eq!(l1_of("x"), n(1));
}

#[test]
fn a_constant_weighs_its_magnitude() {
    assert_eq!(l1_of("-7"), n(7));
}

#[test]
fn a_sum_weighs_its_parts() {
    assert_eq!(l1_of("x+y+z"), n(3));
}

#[test]
fn a_power_multiplies_the_weight() {
    assert_eq!(l1_of("(x+y+z)^3"), n(27));
}

#[test]
fn a_binomial_weights_by_pascal() {
    assert_eq!(l1_of("(x+1)^4"), n(16));
}

#[test]
fn a_division_weights_as_a_product() {
    // `Div` 在界里按乘算：宁可估松，只丢升级机会，不会放过错。
    assert_eq!(l1_of("1/(x+1)"), n(2));
}

#[test]
fn a_bound_past_u128_is_still_representable() {
    // `(x+y+z)^100` 的界约 2·3^100 ≈ 1e48，超出 u128，但 384 位里还装得下。
    assert!(l1_of("(x+y+z)^100").is_some());
    // `(x+1)^1000` 的界是 2^1000，384 位装不下——必须老实报 `None`，
    // 早先这里会静默截断成 0，把弱结论说成整数恒等。
    assert!(l1_of("(x+1)^1000").is_none());
    assert!(l1_of("(x+y+z)^400").is_none());
}
