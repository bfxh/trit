//! Lean `TritMDDApply` 模型锚点：逐层 `apply` 的求值正确性与 `Diff` 差集判等。

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;
use trit_mdd::mdd::TERM_FALSE;
use trit_mdd::{BinOp, Mdd, Packing};

fn vars(names: &[&str]) -> Vec<String> {
    names.iter().map(|s| s.to_string()).collect()
}

fn point(index: usize) -> [Ternary; 2] {
    let digit = |d: usize| match d {
        0 => Ternary::False,
        1 => Ternary::Unknown,
        _ => Ternary::True,
    };
    [digit(index % 3), digit(index / 3)]
}

#[test]
fn lean_trit_mdd_apply_eval_anchor() {
    let names = vars(&["x", "y"]);
    let mut mdd = Mdd::new(Packing::ternary(names).unwrap(), 1_000);
    let x = Expr::Var("x".into());
    let y = Expr::Var("y".into());
    let lhs = mdd
        .build_expr(&Expr::and(x.clone(), y.clone()), Algebra::Kleene)
        .unwrap();
    let rhs = mdd.build_expr(&Expr::or(x, y), Algebra::Kleene).unwrap();
    let diff = mdd.apply(BinOp::Diff, Algebra::Kleene, lhs, rhs).unwrap();
    for i in 0..9 {
        let p = point(i);
        let a = mdd.evaluate(lhs, &p).unwrap();
        let b = mdd.evaluate(rhs, &p).unwrap();
        let expected = if a == b {
            Ternary::False
        } else {
            Ternary::True
        };
        assert_eq!(mdd.evaluate(diff, &p).unwrap(), expected, "{p:?}");
    }
}

#[test]
fn lean_trit_mdd_diff_false_iff_pointwise_equal_anchor() {
    let names = vars(&["x", "y"]);
    let mut mdd = Mdd::new(Packing::ternary(names).unwrap(), 1_000);
    let x = Expr::Var("x".into());
    let y = Expr::Var("y".into());
    let direct = mdd
        .build_expr(&Expr::and(x.clone(), y.clone()), Algebra::Kleene)
        .unwrap();
    let negated = mdd
        .build_expr(
            &Expr::and(Expr::logical_not(Expr::logical_not(x.clone())), y.clone()),
            Algebra::Kleene,
        )
        .unwrap();
    let diff = mdd
        .apply(BinOp::Diff, Algebra::Kleene, direct, negated)
        .unwrap();
    assert_eq!(diff, TERM_FALSE);

    let other = mdd.build_expr(&Expr::or(x, y), Algebra::Kleene).unwrap();
    let diff2 = mdd
        .apply(BinOp::Diff, Algebra::Kleene, direct, other)
        .unwrap();
    assert_ne!(diff2, TERM_FALSE);
    let witness = mdd.witness_to(diff2, Ternary::True).unwrap();
    let witness_point: Vec<Ternary> = witness
        .iter()
        .map(|d| match d {
            0 => Ternary::False,
            1 => Ternary::Unknown,
            _ => Ternary::True,
        })
        .collect();
    assert_eq!(mdd.evaluate(diff2, &witness_point).unwrap(), Ternary::True);
    assert_ne!(
        mdd.evaluate(direct, &witness_point).unwrap(),
        mdd.evaluate(other, &witness_point).unwrap()
    );
}
