//! 有界全枚举复核的独立测试：真值表对齐、反例、预算拒绝。

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::parser::Parser;
use trit_core::value::Ternary;
use trit_eval::Assignment;
use trit_ir::Ir;
use trit_ir::enumerate::{MAX_ENUM_VARS, equivalent, truth_table};

fn parse(text: &str) -> Expr {
    Parser::parse(text).unwrap()
}

fn assignment_at(vars: &[String], index: usize) -> Assignment {
    let mut rest = index;
    let mut assignment = Assignment::new();
    for name in vars {
        let value = match rest % 3 {
            0 => Ternary::False,
            1 => Ternary::Unknown,
            _ => Ternary::True,
        };
        rest /= 3;
        assignment.set(name.as_str(), value);
    }
    assignment
}

#[test]
fn truth_table_matches_expression_eval() {
    let expr = parse("(a & b) | (!c)");
    let ir = Ir::from_expr(&expr).unwrap();
    let mut vars = ir.variables();
    vars.sort();
    vars.dedup();
    assert_eq!(vars, ["a", "b", "c"]);
    for alg in Algebra::ALL {
        let table = truth_table(&ir, &vars, alg).unwrap();
        assert_eq!(table.len(), 27, "alg={alg}");
        for (index, value) in table.into_iter().enumerate() {
            let assignment = assignment_at(&vars, index);
            assert_eq!(
                value,
                trit_eval::eval(&expr, &assignment, alg),
                "alg={alg} index={index}"
            );
        }
    }
}

#[test]
fn equivalent_returns_the_first_counterexample() {
    let before = Ir::from_expr(&parse("a & b")).unwrap();
    let after = Ir::from_expr(&parse("a | b")).unwrap();
    let vars = vec!["a".to_string(), "b".to_string()];
    let witness = equivalent(&before, &after, &vars, Algebra::Kleene)
        .unwrap()
        .expect("K3 下 a&b 与 a|b 不等价");
    assert_eq!(witness.assignment.len(), 2);
    assert_eq!(witness.assignment[0], ("a".to_string(), Ternary::Unknown));
    assert_eq!(witness.assignment[1], ("b".to_string(), Ternary::False));
    assert_eq!(witness.before, Ternary::False);
    assert_eq!(witness.after, Ternary::Unknown);
}

#[test]
fn too_many_variables_is_refused() {
    let expr = parse("a & b & c & d & e & f & g & h & i");
    let ir = Ir::from_expr(&expr).unwrap();
    let vars = ir.variables();
    assert_eq!(vars.len(), 9);
    assert_eq!(MAX_ENUM_VARS, 8);
    assert!(truth_table(&ir, &vars, Algebra::Kleene).is_err());
    assert!(
        equivalent(&ir, &ir, &vars, Algebra::Kleene).is_err(),
        "超过预算必须拒绝，而不是退回抽样"
    );
}

#[test]
fn constants_need_no_assignments() {
    let ir = Ir::from_expr(&Expr::Const(Ternary::True)).unwrap();
    let vars: Vec<String> = Vec::new();
    for alg in Algebra::ALL {
        let table = truth_table(&ir, &vars, alg).unwrap();
        assert_eq!(table, [Ternary::True], "alg={alg}");
        assert!(
            equivalent(&ir, &ir, &vars, alg).unwrap().is_none(),
            "alg={alg}"
        );
    }
}
