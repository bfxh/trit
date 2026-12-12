//! e-graph 大表达式基准的具体用例。

use super::super::super::*;
use trit_core::Parser;

pub(super) fn run() {
    fn build(depth: usize, seed: usize) -> String {
        if depth == 0 {
            return format!("v{}", seed % 12);
        }
        let ops = ["&", "|", "^", "=>"];
        let left = build(depth - 1, seed * 2 + 1);
        let right = build(depth - 1, seed * 2 + 2);
        format!("({left} {} {right})", ops[(seed + depth) % ops.len()])
    }

    let source = build(10, 0);
    let expr = Parser::parse(&source).unwrap();
    let options = RewriteOptions {
        max_rounds: 32,
        node_limit: 16_384,
        ..RewriteOptions::default()
    };
    let started = std::time::Instant::now();
    let report = rewrite_with(&expr, Algebra::Kleene, options);
    let elapsed = started.elapsed();
    trit_log::error!(
        "large egraph (balanced): {} source chars, {} nodes → {} e-classes, {} rounds, saturated={}, {elapsed:?}",
        source.len(),
        report.nodes,
        report.e_nodes,
        report.rounds,
        report.saturated
    );

    // 宽表达式：大量 `(a & b) | (a & c)` 因子项，专门制造一轮内的多次合并。
    let mut wide = String::from("(v0 & v1) | (v0 & v2)");
    for i in 1..200 {
        let a = i % 12;
        let b = (i * 5 + 1) % 12;
        let c = (i * 7 + 2) % 12;
        wide.push_str(&format!(" | ((v{a} & v{b}) | (v{a} & v{c}))"));
    }
    let expr = Parser::parse(&wide).unwrap();
    let options = RewriteOptions {
        max_rounds: 32,
        node_limit: 16_384,
        ..RewriteOptions::default()
    };
    let started = std::time::Instant::now();
    let report = rewrite_with(&expr, Algebra::Kleene, options);
    let elapsed = started.elapsed();
    trit_log::error!(
        "large egraph (wide): {} source chars, {} nodes → {} e-classes, {} rounds, saturated={}, {elapsed:?}",
        wide.len(),
        report.nodes,
        report.e_nodes,
        report.rounds,
        report.saturated
    );

    // 唯一叶子宽树：几乎每个子式都是新 e-class，用来量头索引对
    // “多 class、每 class 少量节点”的收益；深度控制在解析器/递归上限内。
    fn unique(depth: usize, counter: &mut usize, seed: usize) -> Expr {
        if depth == 0 {
            let leaf = Expr::Var(format!("x{counter}"));
            *counter += 1;
            return leaf;
        }
        let left = unique(depth - 1, counter, seed * 2 + 1);
        let right = unique(depth - 1, counter, seed * 2 + 2);
        match (seed + depth) % 5 {
            0 => Expr::And(Box::new(left), Box::new(right)),
            1 => Expr::Or(Box::new(left), Box::new(right)),
            2 => Expr::Xor(Box::new(left), Box::new(right)),
            3 => Expr::Implies(Box::new(left), Box::new(right)),
            _ => Expr::Equiv(Box::new(left), Box::new(right)),
        }
    }
    let mut counter = 0;
    let expr = unique(12, &mut counter, 0);
    let options = RewriteOptions {
        max_rounds: 4,
        node_limit: 16_384,
        ..RewriteOptions::default()
    };
    let started = std::time::Instant::now();
    let report = rewrite_with(&expr, Algebra::Kleene, options);
    let elapsed = started.elapsed();
    trit_log::error!(
        "large egraph (unique): {} leaves, {} nodes → {} e-classes, {} rounds, saturated={}, {elapsed:?}",
        counter,
        report.nodes,
        report.e_nodes,
        report.rounds,
        report.saturated
    );
}
