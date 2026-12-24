//! `Ir::to_expr` 与 `enumerate::eval_matrix` 的 Lean 模型锚点。

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;
use trit_ir::Ir;

#[test]
fn ir_roundtrip_refines_model() {
    let x = Expr::Var("x".into());
    let exprs = vec![
        Expr::Const(Ternary::Unknown),
        x.clone(),
        Expr::logical_not(x.clone()),
        Expr::and(x.clone(), Expr::Var("y".into())),
    ];
    for expr in exprs {
        let ir = Ir::from_expr(&expr).unwrap();
        assert_eq!(ir.to_expr().expect("within lower depth"), expr);
        let mut vars = expr.variables();
        vars.sort();
        vars.dedup();
        for alg in Algebra::ALL {
            let matrix = trit_ir::enumerate::eval_matrix(&expr, alg);
            assert_eq!(matrix.len(), 3usize.pow(vars.len() as u32));
            let table =
                trit_ir::enumerate::truth_table(&ir, &vars, alg).expect("within enum budget");
            assert_eq!(table, matrix);
        }
    }
}
