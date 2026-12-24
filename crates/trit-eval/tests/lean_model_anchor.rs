//! `trit-eval` 的代码级锚点：把真实求值/化简/枚举/赋值编号路径与
//! `EvalSpec` / `SimplifySpec` / `EvalEntrySpec` / `EvalEnumSpec` 的模型对拍。

use std::collections::HashMap;

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::bits::{BitPlane, TriBit};
use trit_core::limits::Limits;
use trit_core::value::Ternary;
use trit_eval::Assignment;
use trit_eval::eval::{
    assignment_index, decode_assignment, equivalent_within, eval, eval_bitwise, eval_within,
    truth_table, try_assignment_index, try_decode_assignment,
};
use trit_eval::simplify::simplify;

fn var(name: &str) -> Expr {
    Expr::Var(name.into())
}

fn samples() -> Vec<Expr> {
    let a = var("a");
    let b = var("b");
    vec![
        Expr::Const(Ternary::False),
        Expr::Const(Ternary::Unknown),
        Expr::Const(Ternary::True),
        a.clone(),
        Expr::logical_not(a.clone()),
        Expr::and(a.clone(), b.clone()),
        Expr::or(a.clone(), b.clone()),
        Expr::xor(a.clone(), b.clone()),
        Expr::implies(a.clone(), b.clone()),
        Expr::equiv(a.clone(), b.clone()),
        Expr::and(
            Expr::implies(a.clone(), b.clone()),
            Expr::implies(b.clone(), a.clone()),
        ),
        Expr::or(
            Expr::and(a.clone(), b.clone()),
            Expr::Const(Ternary::Unknown),
        ),
    ]
}

fn all_assignments(vars: &[&str]) -> Vec<Assignment> {
    let total = 3usize.pow(vars.len() as u32);
    (0..total)
        .map(|mut code| {
            let mut assignment = Assignment::new();
            for name in vars {
                let value = match code % 3 {
                    0 => Ternary::False,
                    1 => Ternary::True,
                    _ => Ternary::Unknown,
                };
                code /= 3;
                assignment.set(*name, value);
            }
            assignment
        })
        .collect()
}

fn direct_eval(expr: &Expr, assignment: &Assignment, alg: Algebra) -> Ternary {
    match expr {
        Expr::Const(v) => *v,
        Expr::Var(name) => assignment.get(name).unwrap_or(Ternary::Unknown),
        Expr::Not(a) => alg.not(direct_eval(a, assignment, alg)),
        Expr::And(a, b) => alg.and(
            direct_eval(a, assignment, alg),
            direct_eval(b, assignment, alg),
        ),
        Expr::Or(a, b) => alg.or(
            direct_eval(a, assignment, alg),
            direct_eval(b, assignment, alg),
        ),
        Expr::Xor(a, b) => alg.strong_add(
            direct_eval(a, assignment, alg),
            direct_eval(b, assignment, alg),
        ),
        Expr::Implies(a, b) => alg.implies(
            direct_eval(a, assignment, alg),
            direct_eval(b, assignment, alg),
        ),
        Expr::Equiv(a, b) => alg.equiv(
            direct_eval(a, assignment, alg),
            direct_eval(b, assignment, alg),
        ),
    }
}

fn plane_for(which: usize) -> TriBit {
    let mut ones = 0u64;
    let mut unknowns = 0u64;
    for bit in 0..64u32 {
        let value = match ((bit as usize) * 3 + which * 5) % 7 {
            0 | 1 => Ternary::False,
            2..=4 => Ternary::True,
            _ => Ternary::Unknown,
        };
        match value {
            Ternary::True => ones |= 1u64 << bit,
            Ternary::Unknown => unknowns |= 1u64 << bit,
            Ternary::False => {}
        }
    }
    TriBit {
        ones: BitPlane(ones),
        unknowns: BitPlane(unknowns),
    }
}

#[test]
fn eval_bitwise_refines_model() {
    let planes = vec![plane_for(0), plane_for(1)];
    let mut vars = HashMap::new();
    vars.insert("a".to_string(), 0usize);
    vars.insert("b".to_string(), 1usize);
    for expr in samples() {
        for alg in Algebra::ALL {
            let got = eval_bitwise(&expr, &planes, &vars, alg);
            for bit in 0..64u32 {
                let mut assignment = Assignment::new();
                for (name, idx) in &vars {
                    assignment.set(name.clone(), planes[*idx].get(bit));
                }
                assert_eq!(
                    got.get(bit),
                    eval(&expr, &assignment, alg),
                    "eval_bitwise alg={alg:?} bit={bit}"
                );
            }
        }
    }
}

#[test]
fn eval_simplify_refines_model() {
    let assignments = all_assignments(&["a", "b"]);
    for expr in samples() {
        for alg in Algebra::ALL {
            let simplified = simplify(&expr, alg);
            assert_eq!(simplify(&simplified, alg), simplified, "idempotent");
            for assignment in &assignments {
                assert_eq!(
                    eval(&simplified, assignment, alg),
                    eval(&expr, assignment, alg),
                    "simplify preserves semantics alg={alg:?}"
                );
            }
        }
    }
}

#[test]
fn eval_scalar_entry_refines_model() {
    let assignments = all_assignments(&["a", "b"]);
    let generous = Limits {
        max_depth: 1024,
        max_nodes: 1024,
        max_vars: 12,
        max_rows: 1_000_000,
    };
    for expr in samples() {
        for alg in Algebra::ALL {
            for assignment in &assignments {
                let expected = direct_eval(&expr, assignment, alg);
                assert_eq!(eval(&expr, assignment, alg), expected);
                assert_eq!(eval_within(&expr, assignment, alg, generous), Ok(expected));
            }
        }
    }
    let tiny = Limits {
        max_depth: 1,
        max_nodes: 1,
        max_vars: 1,
        max_rows: 1,
    };
    let expr = Expr::and(var("a"), var("b"));
    let assignment = Assignment::new();
    assert!(eval_within(&expr, &assignment, Algebra::Kleene, tiny).is_err());
}

#[test]
fn eval_enumerate_codec_refines_model() {
    let vars: Vec<String> = ["a", "b", "c"].into_iter().map(String::from).collect();
    let assignments = all_assignments(&["a", "b", "c"]);
    for assignment in &assignments {
        let index = try_assignment_index(assignment, &vars).expect("in domain");
        assert_eq!(assignment_index(assignment, &vars), Some(index));
        let decoded = try_decode_assignment(index, &vars).expect("in domain");
        for name in &vars {
            assert_eq!(decoded.get(name), assignment.get(name));
        }
        let lossy = decode_assignment(index, &vars);
        assert_eq!(lossy.variables(), *vars);
        assert_eq!(lossy.len(), vars.len());
        assert!(!lossy.is_empty());
    }
    assert!(try_decode_assignment(27, &vars).is_err());
    assert!(try_assignment_index(&Assignment::new(), &["a".into(), "a".into()]).is_err());
    assert!(try_decode_assignment(0, &["a".into(), "a".into()]).is_err());

    for expr in samples() {
        for alg in Algebra::ALL {
            let table = truth_table(&expr, alg).expect("within default budget");
            assert_eq!(table.variables, expr.variables());
            for (index, expected) in table.values.iter().enumerate() {
                let assignment = try_decode_assignment(index as u64, &table.variables).unwrap();
                assert_eq!(eval(&expr, &assignment, alg), *expected);
            }
            let eq = equivalent_within(&expr, &expr, alg, Limits::default()).unwrap();
            assert!(eq.equivalent);
            assert!(eq.counterexample.is_none());
        }
    }
    let a = Expr::and(var("a"), Expr::Const(Ternary::True));
    let b = var("a");
    for alg in Algebra::ALL {
        assert!(
            equivalent_within(&a, &b, alg, Limits::default())
                .unwrap()
                .equivalent
        );
    }
}
