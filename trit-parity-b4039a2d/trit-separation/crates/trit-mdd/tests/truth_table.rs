//! 真值表 → 规范 MDD 构造的回归：逐点求值、与 build_expr 同图、预算/形状拒收。

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;
use trit_eval::{decode_assignment, eval};
use trit_mdd::{Mdd, Packing};

fn table_of(expr: &Expr, vars: &[String], alg: Algebra) -> Vec<Ternary> {
    let n = 3usize.pow(vars.len() as u32);
    (0..n)
        .map(|index| {
            let assignment = decode_assignment(index as u64, vars);
            eval(expr, &assignment, alg)
        })
        .collect()
}

fn vars(names: &[&str]) -> Vec<String> {
    names.iter().map(|s| s.to_string()).collect()
}

#[test]
fn table_roundtrip_kleene_implies_chain() {
    let names = vars(&["a", "b", "c", "d"]);
    let mut e = Expr::Var("d".into());
    for name in ["c", "b", "a"] {
        e = Expr::implies(Expr::Var(name.into()), e);
    }
    let values = table_of(&e, &names, Algebra::Kleene);
    for packing in [
        Packing::ternary(names.clone()).unwrap(),
        Packing::packed(names.clone(), 2).unwrap(),
        Packing::packed(names.clone(), 3).unwrap(),
    ] {
        let mut mdd = Mdd::new(packing, 10_000);
        let root = mdd.from_truth_table(&values).unwrap();
        for (index, expected) in values.iter().enumerate() {
            let assignment = decode_assignment(index as u64, &names);
            let point: Vec<Ternary> = names
                .iter()
                .map(|n| assignment.get(n).unwrap_or(Ternary::Unknown))
                .collect();
            assert_eq!(mdd.evaluate(root, &point).unwrap(), *expected, "{index}");
        }
    }
}

#[test]
fn table_is_canonical_same_root_as_build_expr() {
    let names = vars(&["x", "y", "z"]);
    let e = Expr::or(
        Expr::and(Expr::Var("x".into()), Expr::Var("y".into())),
        Expr::and(Expr::Var("y".into()), Expr::Var("z".into())),
    );
    let values = table_of(&e, &names, Algebra::Kleene);
    let mut mdd = Mdd::new(Packing::ternary(names.clone()).unwrap(), 10_000);
    let from_expr = mdd.build_expr(&e, Algebra::Kleene).unwrap();
    let from_table = mdd.from_truth_table(&values).unwrap();
    assert_eq!(from_expr, from_table);
}

#[test]
fn table_shares_isomorphic_subgraphs() {
    // 只用 x0 的函数：不管 n 多大，规范图应该只有 1 个非终端节点。
    let names = vars(&["x0", "x1", "x2", "x3"]);
    let values: Vec<Ternary> = (0..81)
        .map(|index| match index % 3 {
            0 => Ternary::False,
            1 => Ternary::True,
            _ => Ternary::Unknown,
        })
        .collect();
    let mut mdd = Mdd::new(Packing::ternary(names).unwrap(), 100);
    let root = mdd.from_truth_table(&values).unwrap();
    assert_eq!(mdd.size(), 1);
    assert_eq!(mdd.level_of(root), Some(0));
}

#[test]
fn table_rejects_wrong_length_and_binary_packing() {
    let names = vars(&["a", "b"]);
    let mut mdd = Mdd::new(Packing::ternary(names.clone()).unwrap(), 100);
    assert!(mdd.from_truth_table(&[Ternary::False; 8]).is_err());
    let mask = vec![true, false];
    let mut binary = Mdd::new(Packing::new(names, &mask, 1).unwrap(), 100);
    assert!(binary.from_truth_table(&[Ternary::False; 9]).is_err());
}
