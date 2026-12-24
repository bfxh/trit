//! `Assignment` 元数据与 `simplify` 派生接口的 Lean 模型锚点（拆自数据驱动锚点，
//! 保持既有文件模块预算上限不变）。

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::limits::Limits;
use trit_core::value::Ternary;
use trit_eval::Assignment;
use trit_eval::eval::{equivalent_within, truth_table};
use trit_eval::simplify::{constant_value, semantic_fingerprint, semantically_equal};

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
    ]
}

#[test]
fn assignment_meta_refines_model() {
    let mut assignment = Assignment::new();
    assert!(assignment.is_empty());
    assert_eq!(assignment.len(), 0);
    assert!(assignment.variables().is_empty());
    assignment.set("x", Ternary::True);
    assignment.set("y", Ternary::Unknown);
    assignment.set("x", Ternary::False);
    let got = assignment.variables();
    assert_eq!(got, vec!["x".to_string(), "y".to_string()]);
    assert_eq!(assignment.len(), got.len());
    assert!(!assignment.is_empty());
    assert_eq!(assignment.len(), 2);
}

#[test]
fn simplify_derived_refines_model() {
    const FNV_OFFSET: u64 = 1469598103934665603;
    const FNV_PRIME: u64 = 1099511628211;
    fn fnv_byte(mut hash: u64, byte: u8) -> u64 {
        hash ^= u64::from(byte);
        hash.wrapping_mul(FNV_PRIME)
    }
    fn fingerprint_model(expr: &Expr, alg: Algebra) -> u64 {
        let Ok(table) = truth_table(expr, alg) else {
            return 0;
        };
        let mut hash = FNV_OFFSET;
        for name in &table.variables {
            for byte in name.as_bytes() {
                hash = fnv_byte(hash, *byte);
            }
            hash = fnv_byte(hash, 0xff);
        }
        for value in &table.values {
            hash = fnv_byte(hash, value.as_char() as u8);
        }
        hash
    }
    for expr in samples() {
        for alg in Algebra::ALL {
            let expected_constant = match truth_table(&expr, alg) {
                Ok(table) => table
                    .values
                    .first()
                    .copied()
                    .filter(|first| table.values.iter().all(|value| value == first)),
                Err(_) => None,
            };
            assert_eq!(constant_value(&expr, alg), expected_constant);
            assert_eq!(
                semantic_fingerprint(&expr, alg),
                fingerprint_model(&expr, alg)
            );
            for other in samples() {
                let got = semantically_equal(&expr, other.clone(), alg).expect("within budget");
                let expected = equivalent_within(&expr, &other, alg, Limits::default())
                    .unwrap()
                    .equivalent;
                assert_eq!(got, expected);
            }
        }
    }
    assert_eq!(
        constant_value(&Expr::Const(Ternary::Unknown), Algebra::Kleene),
        Some(Ternary::Unknown)
    );
}
