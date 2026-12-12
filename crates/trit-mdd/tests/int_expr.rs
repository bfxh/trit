//! `Z[x,y,z]` 恒等判定的集成测试。
//!
//! 放在 `tests/` 而不是 `intexpr.rs` 内嵌，是因为 `intexpr.rs` 贴着 192 行的模块预算：
//! 判定逻辑与它的用例应该分开计量。

use trit_mdd::{IntExpr, IntVerdict, Var, prove_int_identity, variables};

fn x() -> IntExpr {
    IntExpr::Var(Var::X)
}

fn y() -> IntExpr {
    IntExpr::Var(Var::Y)
}

#[test]
fn degree_bound_is_structural() {
    let lhs = IntExpr::pow(IntExpr::plus(x(), IntExpr::constant(1)), 2);
    assert_eq!(lhs.degree_bound(), 2);
    // (x + y)^3 的总次数上界是 3。
    let sum = IntExpr::pow(IntExpr::plus(x(), y()), 3);
    assert_eq!(sum.degree_bound(), 3);
}

#[test]
fn variables_are_collected_in_order() {
    let expr = IntExpr::plus(IntExpr::pow(y(), 2), IntExpr::Var(Var::Z));
    assert_eq!(variables(&expr), vec![Var::Y, Var::Z]);
    assert!(variables(&IntExpr::constant(7)).is_empty());
}

#[test]
fn square_of_sum_is_proven() {
    let lhs = IntExpr::pow(IntExpr::plus(x(), IntExpr::constant(1)), 2);
    let rhs = IntExpr::plus(
        IntExpr::plus(
            IntExpr::pow(x(), 2),
            IntExpr::times(IntExpr::constant(2), x()),
        ),
        IntExpr::constant(1),
    );
    match prove_int_identity(&lhs, &rhs) {
        IntVerdict::Proven { expanded } => {
            assert_eq!(expanded.coeff(&[2, 0, 0, 0, 0, 0, 0, 0]), 1);
            assert_eq!(expanded.coeff(&[1, 0, 0, 0, 0, 0, 0, 0]), 2);
        }
        other => panic!("应证成，实际 {other:?}"),
    }
}

#[test]
fn two_variable_identity_is_proven() {
    // (x + y)^2 = x^2 + 2xy + y^2
    let lhs = IntExpr::pow(IntExpr::plus(x(), y()), 2);
    let rhs = IntExpr::plus(
        IntExpr::plus(IntExpr::pow(x(), 2), IntExpr::pow(y(), 2)),
        IntExpr::times(IntExpr::constant(2), IntExpr::times(x(), y())),
    );
    assert!(matches!(
        prove_int_identity(&lhs, &rhs),
        IntVerdict::Proven { .. }
    ));
}

#[test]
fn frobenius_is_refuted_over_integers() {
    // (x+1)^128 ≡ x^128+1 在 GF(2) 上成立，在 Z 上不成立：x 的系数是 128。
    let lhs = IntExpr::pow(IntExpr::plus(x(), IntExpr::constant(1)), 128);
    let rhs = IntExpr::plus(IntExpr::pow(x(), 128), IntExpr::constant(1));
    match prove_int_identity(&lhs, &rhs) {
        IntVerdict::Refuted { term, lhs, rhs } => {
            assert_eq!(term, [1, 0, 0, 0, 0, 0, 0, 0]);
            assert_eq!(lhs, 128);
            assert_eq!(rhs, 0);
        }
        other => panic!("应证伪，实际 {other:?}"),
    }
}

#[test]
fn subtraction_is_negation() {
    // (x - 1)(x + 1) = x^2 - 1
    let lhs = IntExpr::times(
        IntExpr::minus(x(), IntExpr::constant(1)),
        IntExpr::plus(x(), IntExpr::constant(1)),
    );
    let rhs = IntExpr::minus(IntExpr::pow(x(), 2), IntExpr::constant(1));
    assert!(matches!(
        prove_int_identity(&lhs, &rhs),
        IntVerdict::Proven { .. }
    ));
}

#[test]
fn overflow_becomes_unknown() {
    let lhs = IntExpr::pow(IntExpr::plus(x(), IntExpr::constant(1)), 200);
    let rhs = x();
    assert!(matches!(
        prove_int_identity(&lhs, &rhs),
        IntVerdict::Unknown { .. }
    ));
}
