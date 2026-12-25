//! 未赋值变量必须保持未知，不能在 IR 求值里被默认成假。

use trit_core::{algebra::Algebra, ast::Expr, value::Ternary};
use trit_eval::Assignment;
use trit_ir::Ir;

#[test]
fn eval_missing_variable_defaults_to_unknown() {
    let ir = Ir::from_expr(&Expr::and(Expr::Var("a".into()), Expr::Var("b".into()))).unwrap();
    let empty = Assignment::new();
    assert_eq!(ir.eval(&empty, Algebra::Kleene), Ternary::Unknown);
    let mut only_a = Assignment::new();
    only_a.set("a", Ternary::True);
    assert_eq!(ir.eval(&only_a, Algebra::Kleene), Ternary::Unknown);
}
