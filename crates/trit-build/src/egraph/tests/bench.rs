mod cases;

/// 大表达式的 e-graph 读数，专门看“每次合并都 rebuild”与批量 rebuild 的差距。
/// 运行：`cargo test --release -p trit-build --bin trit-build bench_egraph_large -- --ignored --nocapture`
#[test]
#[ignore = "benchmark，不进默认门禁"]
fn bench_egraph_large() {
    cases::run();
}
