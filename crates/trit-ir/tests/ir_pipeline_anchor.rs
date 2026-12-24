//! `Pipeline` 编排与 `enumerate` 语义的 Lean 模型锚点（拆出既有 `ir_code_anchor.rs`，
//! 保持其模块预算上限不变）。

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;
use trit_eval::Assignment;
use trit_ir::Ir;

fn exprs() -> Vec<Expr> {
    let x = Expr::Var("x".into());
    let y = Expr::Var("y".into());
    vec![
        Expr::Const(Ternary::Unknown),
        x.clone(),
        Expr::logical_not(x.clone()),
        Expr::and(x.clone(), y.clone()),
        Expr::or(x.clone(), Expr::Const(Ternary::True)),
    ]
}

fn assignments() -> Vec<Assignment> {
    let mut out = Vec::new();
    for a in [Ternary::False, Ternary::Unknown, Ternary::True] {
        for b in [Ternary::False, Ternary::Unknown, Ternary::True] {
            let mut assignment = Assignment::new();
            assignment.set("x", a).set("y", b);
            out.push(assignment);
        }
    }
    out
}

#[test]
fn pipeline_orchestration_refines_model() {
    let assignments = assignments();
    for expr in exprs() {
        let ir = Ir::from_expr(&expr).unwrap();
        for alg in Algebra::ALL {
            let pipeline = trit_ir::passes::Pipeline::default_pipeline(alg);
            let (plain, plain_reports) = pipeline.run(&ir).expect("plain pipeline");
            let (verified, verified_reports) =
                pipeline.run_verified(&ir).expect("verified pipeline");
            assert_eq!(plain_reports.len(), 3);
            assert_eq!(verified_reports.len(), 3);
            assert_eq!(plain.node_count(), verified.node_count());
            for (before, after) in plain_reports.iter().zip(&verified_reports) {
                assert_eq!(before.name, after.name);
                assert_eq!(before.nodes_before, after.nodes_before);
                assert_eq!(before.nodes_after, after.nodes_after);
            }
            for assignment in &assignments {
                let expected = trit_eval::eval(&expr, assignment, alg);
                assert_eq!(plain.eval(assignment, alg), expected);
                assert_eq!(verified.eval(assignment, alg), expected);
            }
        }
    }
}

#[test]
fn ir_enumerate_refines_model() {
    use trit_ir::enumerate::{EnumError, equivalent, eval_matrix, truth_table};

    for expr in exprs() {
        let ir = Ir::from_expr(&expr).unwrap();
        let mut vars = expr.variables();
        vars.sort();
        vars.dedup();
        for alg in Algebra::ALL {
            let matrix = eval_matrix(&expr, alg);
            assert_eq!(matrix.len(), 3usize.pow(vars.len() as u32));
            let table = truth_table(&ir, &vars, alg).expect("within enum budget");
            assert_eq!(table, matrix, "truth_table matches eval_matrix");
            assert!(
                equivalent(&ir, &ir, &vars, alg)
                    .expect("within enum budget")
                    .is_none()
            );
            let (passed, _) = trit_ir::passes::Pipeline::default_pipeline(alg)
                .run_verified(&ir)
                .expect("verified pipeline");
            assert!(
                equivalent(&ir, &passed, &vars, alg)
                    .expect("within enum budget")
                    .is_none()
            );
        }
    }
    let many: Vec<String> = (0..=8).map(|i| format!("v{i}")).collect();
    let ir = Ir::from_expr(&Expr::Const(Ternary::True)).unwrap();
    let err = truth_table(&ir, &many, Algebra::Kleene).unwrap_err();
    assert!(matches!(err, EnumError::TooManyVars { vars: 9, limit: 8 }));
}
