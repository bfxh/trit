//! 表达式解析器的测试：括号、优先级、变量名与报错位置。

use super::*;
use crate::prove::PExpr;

#[test]
fn parses_operator_precedence() {
    let expr = parse_source("x + 2 * x^2").unwrap();
    assert_eq!(
        expr,
        PExpr::Add(
            Box::new(PExpr::Var(Var::X)),
            Box::new(PExpr::Mul(
                Box::new(PExpr::Const(2)),
                Box::new(PExpr::Pow(Box::new(PExpr::Var(Var::X)), 2)),
            )),
        )
    );
}

#[test]
fn minus_binds_looser_than_pow() {
    let expr = parse_source("-x^2").unwrap();
    assert_eq!(
        expr,
        PExpr::Neg(Box::new(PExpr::Pow(Box::new(PExpr::Var(Var::X)), 2)))
    );
}

#[test]
fn hex_constants_parse() {
    assert_eq!(parse_source("0x11b").unwrap(), PExpr::Const(0x11b));
}

#[test]
fn trailing_garbage_is_rejected() {
    assert!(parse_source("x +").is_err());
    assert!(parse_source("(x+1").is_err());
}

#[test]
fn gf3_normalizes_constants_to_balanced_ternary() {
    assert_eq!(norm3(2), -1, "2 与 -1 在 GF(3) 里是同一个元素");
    assert_eq!(norm3(5), -1);
    assert_eq!(norm3(-1), -1);
    assert_eq!(norm3(-3), 0);
    assert_eq!(norm3(4), 1);
}
