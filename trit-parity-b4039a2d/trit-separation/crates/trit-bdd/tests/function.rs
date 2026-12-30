//! 完整函数口径与真值表构造的回归。

use std::collections::HashSet;

use trit_bdd::{
    BddLimits, BddRequest, boolean_bdd_nodes_from_table, function_bdd_nodes,
    function_bdd_nodes_from_table,
};
use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;
use trit_eval::{decode_assignment, eval};

fn vars(names: &[&str]) -> Vec<String> {
    names.iter().map(|s| s.to_string()).collect()
}

fn table(expr: &Expr, names: &[String], alg: Algebra) -> Vec<Ternary> {
    let n = 3usize.pow(names.len() as u32);
    (0..n)
        .map(|i| {
            let a = decode_assignment(i as u64, names);
            eval(expr, &a, alg)
        })
        .collect()
}

#[test]
fn and_nodes_and_table_agree_in_shape() {
    let names = vars(&["x", "y"]);
    let e = Expr::and(Expr::Var("x".into()), Expr::Var("y".into()));
    let binary: HashSet<String> = HashSet::new();
    let req = BddRequest {
        order: None,
        limits: BddLimits::default(),
    };
    let by_expr = function_bdd_nodes(&e, Algebra::Kleene, &binary, &req).unwrap();
    let t = table(&e, &names, Algebra::Kleene);
    let by_table = function_bdd_nodes_from_table(&names, &t).unwrap();
    // 表达式路径（Encoder）与真值表路径必须给出同一个规范图的节点数。
    assert_eq!(by_expr, by_table);

    // 二值域：x 半不进 BDD。
    let bin: HashSet<String> = names.iter().cloned().collect();
    let b = function_bdd_nodes(&e, Algebra::Kleene, &bin, &req).unwrap();
    assert_eq!(b.unknown_nodes, 0);
    assert_eq!(b.total_nodes, b.true_nodes);
    assert!(b.true_nodes < by_expr.true_nodes, "二值域不再建 x 导轨");
}

#[test]
fn var_table_has_one_node_per_half() {
    let names = vars(&["x"]);
    let t = vec![Ternary::False, Ternary::True, Ternary::Unknown];
    let n = function_bdd_nodes_from_table(&names, &t).unwrap();
    // 单变量半图：t 层 1 个节点 + t=1 下的 x 层 1 个节点，加两根终端 = 4。
    assert_eq!((n.true_nodes, n.unknown_nodes), (4, 4));
}

#[test]
fn table_length_mismatch_is_rejected() {
    let names = vars(&["x", "y"]);
    assert!(function_bdd_nodes_from_table(&names, &[Ternary::False; 8]).is_err());
    assert!(boolean_bdd_nodes_from_table(&names, &[true; 3]).is_err());
}

#[test]
fn constant_false_boolean_table_has_no_nodes() {
    let names = vars(&["a", "b", "c"]);
    assert_eq!(
        boolean_bdd_nodes_from_table(&names, &[false; 8]).unwrap(),
        1
    );
    let mut bits = vec![false; 8];
    bits[0] = true;
    // 单个最小项：三层三个内部节点 + 两根终端。
    assert_eq!(boolean_bdd_nodes_from_table(&names, &bits).unwrap(), 5);
}
