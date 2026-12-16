//! 旧版重写时序的测试替身：每次合并立即 `union`（内部 rebuild），轮末不再统一 rebuild。
use super::super::super::*;
use std::collections::HashMap;

pub(super) fn rewrite_legacy(expr: &Expr, alg: Algebra, options: RewriteOptions) -> RewriteReport {
    let rules: Vec<Rule> = rule_book()
        .into_iter()
        .filter(|rule| rule_holds(rule, alg))
        .collect();
    assert!(!rules.is_empty(), "差分测试的每种代数都应有规则");
    let mut graph = EGraph::new();
    let root = graph.add(expr);
    let mut fired: Vec<&'static str> = Vec::new();
    let mut rounds = 0;
    let mut saturated = false;
    for _ in 0..options.max_rounds {
        rounds += 1;
        let mut changed = false;
        let classes: Vec<ClassId> = (0..graph.classes.len())
            .filter(|class| graph.find(*class) == *class)
            .collect();
        for class in classes {
            for rule in &rules {
                let mut subst = HashMap::new();
                if !graph.match_pattern(&rule.lhs, class, &mut subst) {
                    continue;
                }
                let target = graph.rhs_class(&rule.rhs, &subst);
                if graph.find(class) != graph.find(target) {
                    graph.union(class, target);
                    fired.push(rule.name);
                    changed = true;
                }
            }
            if graph.classes.len() > options.node_limit {
                break;
            }
        }
        if graph.classes.len() > options.node_limit || !changed {
            saturated = !changed;
            break;
        }
    }
    let e_nodes = (0..graph.classes.len())
        .filter(|class| graph.find(*class) == *class)
        .count();
    let (rewritten, cost, nodes) = graph.extract(root, options.cost);
    fired.sort_unstable();
    fired.dedup();
    RewriteReport {
        expr: rewritten,
        rules: fired,
        rounds,
        e_nodes,
        saturated,
        cost,
        nodes,
    }
}
