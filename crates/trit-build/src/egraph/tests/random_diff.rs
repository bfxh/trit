//! 随机差分：批量 rebuild 与旧“每次 union 都 rebuild”必须在同一输入上等价。
//!
//! 这里不复制生产实现的规则表，只复制旧版的合并时序：每次合并立即 `union`，
//! 其余匹配/提取仍走同一套 `EGraph`。随机表达式覆盖常量、五种算子、重复变量
//! 和较深层嵌套，避免只验证手写小样例。

use super::super::*;
use legacy::rewrite_legacy;
use trit_core::Parser;
use trit_core::value::Ternary;
use trit_eval::eval::{Assignment, eval};

mod legacy;

/// 确定性 xorshift；测试不引入 `rand`，失败可复现。
fn next_rng(state: &std::cell::Cell<u64>) -> u64 {
    let mut x = state.get();
    x ^= x << 13;
    x ^= x >> 7;
    x ^= x << 17;
    state.set(x);
    x
}

fn pick(state: &std::cell::Cell<u64>, modulo: usize) -> usize {
    (next_rng(state) as usize) % modulo
}

fn gen_expr(state: &std::cell::Cell<u64>, depth: usize, vars: usize) -> Expr {
    if depth == 0 {
        return match pick(state, 4) {
            0 => Expr::Const(Ternary::False),
            1 => Expr::Const(Ternary::Unknown),
            2 => Expr::Const(Ternary::True),
            _ => Expr::Var(format!("v{}", pick(state, vars))),
        };
    }
    if pick(state, 5) == 0 {
        return Expr::Not(Box::new(gen_expr(state, depth - 1, vars)));
    }
    let left = Box::new(gen_expr(state, depth - 1, vars));
    let right = Box::new(gen_expr(state, depth - 1, vars));
    match pick(state, 5) {
        0 => Expr::And(left, right),
        1 => Expr::Or(left, right),
        2 => Expr::Xor(left, right),
        3 => Expr::Implies(left, right),
        _ => Expr::Equiv(left, right),
    }
}

fn assert_same_truth(batch: &Expr, legacy: &Expr, alg: Algebra) {
    let mut names = batch.variables();
    for name in legacy.variables() {
        if !names.contains(&name) {
            names.push(name);
        }
    }
    let count = 3usize.pow(names.len() as u32);
    for code in 0..count {
        let mut assignment = Assignment::new();
        let mut rest = code;
        for name in &names {
            let value = match rest % 3 {
                0 => Ternary::False,
                1 => Ternary::Unknown,
                _ => Ternary::True,
            };
            rest /= 3;
            assignment.set(name.clone(), value);
        }
        assert_eq!(
            eval(batch, &assignment, alg),
            eval(legacy, &assignment, alg),
            "批量 rebuild 与逐次 rebuild 在 {alg:?} 下不等价"
        );
    }
}

fn assert_rewrite_same(expr: &Expr, alg: Algebra, options: RewriteOptions, label: &str) {
    let batch = rewrite_with(expr, alg, options);
    let legacy = rewrite_legacy(expr, alg, options);
    assert_eq!(
        batch.saturated, legacy.saturated,
        "{label} / {alg:?}：饱和状态不一致"
    );
    assert_same_truth(&batch.expr, &legacy.expr, alg);
    // 规则必须保持原表达式语义；这同时检查批量路径没有丢掉合并。
    assert_same_truth(expr, &batch.expr, alg);
}

#[test]
fn batch_rebuild_matches_per_union_rebuild_on_random_expressions() {
    let rng = std::cell::Cell::new(0x5eed_1234_abcd_9876);
    let options = RewriteOptions {
        max_rounds: 24,
        node_limit: 4096,
        ..RewriteOptions::default()
    };
    for case in 0..64 {
        let expr = gen_expr(&rng, 5, 6);
        for alg in [Algebra::Kleene, Algebra::Lukasiewicz, Algebra::Bochvar] {
            assert_rewrite_same(&expr, alg, options, &format!("case {case}"));
        }
    }

    // 固定宽因子式：专门覆盖“一轮内同一变量被反复合并”的批处理路径。
    let mut wide = String::from("(v0 & v1) | (v0 & v2)");
    for i in 1..12 {
        let a = i % 6;
        let b = (i * 5 + 1) % 6;
        let c = (i * 7 + 2) % 6;
        wide.push_str(&format!(" | ((v{a} & v{b}) | (v{a} & v{c}))"));
    }
    let expr = Parser::parse(&wide).expect("宽因子式必须能解析");
    for alg in [Algebra::Kleene, Algebra::Lukasiewicz, Algebra::Bochvar] {
        assert_rewrite_same(&expr, alg, options, "wide");
    }
}
