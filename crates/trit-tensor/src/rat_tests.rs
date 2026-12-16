use super::*;

#[test]
fn parses_and_reduces() {
    assert_eq!(
        Rat::parse("3/6").expect("合法"),
        Rat::new(1, 2).expect("合法")
    );
    assert_eq!(
        Rat::parse("-4").expect("合法"),
        Rat::new(-4, 1).expect("合法")
    );
    assert_eq!(Rat::parse("0/7").expect("合法"), Rat::ZERO);
    assert_eq!(Rat::parse("1.5"), Err(RatError::Syntax));
    assert_eq!(Rat::parse("1/0"), Err(RatError::ZeroDenominator));
}

#[test]
fn adds_and_multiplies() {
    let half = Rat::new(1, 2).expect("合法");
    let third = Rat::new(1, 3).expect("合法");
    assert_eq!(
        half.checked_add(third).expect("不溢出"),
        Rat::new(5, 6).expect("合法")
    );
    assert_eq!(
        half.checked_mul(third).expect("不溢出"),
        Rat::new(1, 6).expect("合法")
    );
    assert!(half.checked_add(third).expect("不溢出").to_string() == "5/6");
}

#[test]
fn reports_overflow_instead_of_wrapping() {
    let big = Rat::new(i128::MAX, 1).expect("合法");
    assert!(big.checked_add(Rat::ONE).is_none());
    assert!(big.checked_mul(big).is_none());
}

#[test]
fn handles_i128_min_without_panic() {
    assert_eq!(Rat::new(1, i128::MIN), Err(RatError::Overflow));
    assert_eq!(Rat::new(i128::MIN, -1), Err(RatError::Overflow));
    assert_eq!(Rat::new(i128::MIN, i128::MIN), Ok(Rat::ONE));
    assert_eq!(Rat::new(0, i128::MIN), Ok(Rat::ZERO));
    assert_eq!(
        Rat::new(i128::MIN, 1).expect("合法").to_string(),
        i128::MIN.to_string()
    );
}

#[test]
fn counts_bits() {
    assert_eq!(Rat::ONE.bits(), 1);
    assert_eq!(Rat::new(-3, 4).expect("合法").bits(), 3);
}
