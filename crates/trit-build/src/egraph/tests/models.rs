//! 代价模型与 e-matching 索引的回归测试。

use super::super::*;
use trit_core::Parser;

#[test]
fn cost_model_chooses_a_different_expression() {
    // A：5 个节点、2 个门、面积 4 半单位、延迟 2；
    // B：3 个节点、3 个门、面积 6 半单位、延迟 1。
    // 节点/延迟选 B，门/面积选 A——四种模型给出两种答案。
    let a = Parser::parse("(a & b) & c").unwrap();
    let b = Parser::parse("a <=> b").unwrap();
    let mut graph = EGraph::new();
    let left = graph.add(&a);
    let right = graph.add(&b);
    graph.union(left, right);
    let (by_nodes, nodes_cost, _) = graph.extract(left, CostModel::Nodes);
    let (by_gates, gates_cost, _) = graph.extract(left, CostModel::Gates);
    let (by_area, area_cost, _) = graph.extract(left, CostModel::Area);
    let (by_latency, latency_cost, _) = graph.extract(left, CostModel::Latency);
    assert_eq!(by_nodes.to_infix(), "(a ≡ b)", "节点数 3 < 5");
    assert_eq!(by_gates.to_infix(), "((a ∧ b) ∧ c)", "门数 2 < 3");
    assert_eq!(by_area.to_infix(), "((a ∧ b) ∧ c)", "面积 4 < 6");
    assert_eq!(by_latency.to_infix(), "(a ≡ b)", "延迟 1 < 2");
    assert_eq!(nodes_cost, 3);
    assert_eq!(gates_cost, 2);
    assert_eq!(area_cost, 4);
    assert_eq!(latency_cost, 1);
}

#[test]
fn report_cost_matches_the_model() {
    let expr = Parser::parse("a => b").unwrap();
    for model in [
        CostModel::Nodes,
        CostModel::Gates,
        CostModel::Area,
        CostModel::Latency,
    ] {
        let report = rewrite_with(
            &expr,
            Algebra::Kleene,
            RewriteOptions {
                cost: model,
                ..RewriteOptions::default()
            },
        );
        assert_eq!(
            (report.cost, report.nodes),
            expr_stats(&report.expr, model),
            "{model:?} 的报告代价必须与表达式重算一致"
        );
    }
}

#[test]
fn ematch_index_lists_every_root_class_with_the_matching_head() {
    let expr = Parser::parse("(a & b) | (a & c) | !d").unwrap();
    let mut graph = EGraph::new();
    graph.add(&expr);
    for class in 0..graph.classes.len() {
        if graph.root(class) != class {
            continue;
        }
        if graph.classes[class]
            .iter()
            .any(|kind| matches!(kind, Kind::Not(_)))
        {
            assert!(
                graph.index.not().contains(&class),
                "含 Not 的根 class {class} 没进索引"
            );
        }
        for op in [Op::And, Op::Or, Op::Xor, Op::Implies, Op::Equiv] {
            if graph.classes[class]
                .iter()
                .any(|kind| matches!(kind, Kind::Bin(kind_op, ..) if *kind_op == op))
            {
                assert!(
                    graph.index.bin(op).contains(&class),
                    "含 {op:?} 的根 class {class} 没进索引"
                );
            }
        }
    }
    let ands = graph.candidates(&bin(Op::And, v("a"), v("b")));
    let ors = graph.candidates(&bin(Op::Or, v("a"), v("b")));
    assert_eq!(ands.len(), 2, "两个 And 子式应各占一个候选 class");
    assert_eq!(ors.len(), 2, "两个 Or 子式应各占一个候选 class");
    graph.union(ands[0], ands[1]);
    assert!(
        !graph.candidates(&bin(Op::And, v("a"), v("b"))).is_empty(),
        "合并后 And 头索引不能丢"
    );
}
