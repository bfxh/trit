//! 有理值的钉子：约分、符号归一、交叉相乘，以及「分母为 1 时原样不动」。

use super::Frac;

fn frac(num: i128, den: i128) -> Frac {
    Frac::new(num, den).expect("这些分母都不为零")
}

/// `6/4` 要约成 `3/2`：不约分会让分母在连加连乘里滚雪球，最后撞 `i128` 上限。
#[test]
fn a_common_factor_is_cancelled() {
    let value = frac(6, 4);
    assert_eq!((value.num, value.den), (3, 2));
}

/// 负号一律收进分子：`6/-4` 与 `-6/4` 是同一个值，也应当是同一个表示。
#[test]
fn the_sign_lives_in_the_numerator() {
    let (a, b) = (frac(6, -4), frac(-6, 4));
    assert_eq!((a.num, a.den), (-3, 2));
    assert_eq!((a.num, a.den), (b.num, b.den));
}

/// 零一律写成 `0/1`：`0/5` 不约分会让分母白占位，后续相乘的界也跟着虚高。
#[test]
fn zero_collapses_to_a_plain_zero() {
    let value = frac(0, 5);
    assert_eq!((value.num, value.den), (0, 1));
    assert_eq!(value.to_string(), "0");
}

/// `2/4` 与 `1/2` 在约分前就相等；`same` 判的是值，不是表示。
#[test]
fn equality_is_by_value_not_by_representation() {
    assert_eq!(frac(2, 4).same(&frac(1, 2)), Some(true));
    assert_eq!(frac(1, 2).same(&frac(1, 3)), Some(false));
}

/// 分母为 1 时原样返回：多项式求值全程走这条，不给网格加 `gcd` 的开销。
#[test]
fn an_integer_is_left_untouched() {
    let value = frac(-12345678901234567890, 1);
    assert_eq!((value.num, value.den), (-12345678901234567890, 1));
}

/// 交叉相乘溢出就得说「比不了」，不能悄悄当成相等。
#[test]
fn overflow_in_the_cross_product_is_incomparable() {
    let big = frac(i128::MAX, 1);
    let half = frac(1, 2);
    assert_eq!(big.same(&half), None);
}
