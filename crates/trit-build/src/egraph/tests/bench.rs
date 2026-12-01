use super::*;

/// 大表达式的 e-graph 读数，专门看“每次合并都 rebuild”与批量 rebuild 的差距。
/// 运行：`cargo test --release -p trit-build --bin trit-build bench_egraph_large -- --ignored --nocapture`
#[test]
#[ignore = "benchmark，不进默认门禁"]
fn bench_egraph_large() {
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
}
