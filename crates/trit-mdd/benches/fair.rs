//! 公平口径重测：`trit-bdd` 的 `Encoder` 加入子树记忆化后，按**完整三值函数**
//! （`True` 半 + `Unknown` 半，不含合法域守卫）重新对比 MDD vs 双导轨 BDD，
//! 再补 Ł3/B3 与等价判定 / 反例提取的同题计时。
//!
//! 运行：`cargo bench -p trit-mdd --bench fair`
//! 不设阈值：墙钟受机器影响，只给同机可复算的读数。

use std::collections::HashSet;
use std::hint::black_box;

use trit_bdd::{
    BddLimits, BddRequest, VarOrder, equivalent_bdd_with, function_bdd_nodes, order_variables,
};
use trit_bench::Bench;
use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_mdd::{Config, Decision, Mdd, Packing, decide_equiv};

const LIMIT: usize = 2_000_000;
const ROUNDS: usize = 15;

fn vars_of(n: usize) -> Vec<String> {
    (0..n).map(|i| format!("x{i}")).collect()
}

fn var(vars: &[String], i: usize) -> Expr {
    Expr::Var(vars[i].clone())
}

type Builder = fn(&[String]) -> Expr;

fn and_chain(vars: &[String]) -> Expr {
    let mut e = var(vars, 0);
    for name in &vars[1..] {
        e = Expr::and(e, Expr::Var(name.clone()));
    }
    e
}

fn and_chain_right(vars: &[String]) -> Expr {
    let mut e = var(vars, vars.len() - 1);
    for i in (0..vars.len() - 1).rev() {
        e = Expr::and(var(vars, i), e);
    }
    e
}

fn or_chain(vars: &[String]) -> Expr {
    let mut e = var(vars, 0);
    for name in &vars[1..] {
        e = Expr::or(e, Expr::Var(name.clone()));
    }
    e
}

fn xor_chain(vars: &[String]) -> Expr {
    let mut e = var(vars, 0);
    for name in &vars[1..] {
        e = Expr::xor(e, Expr::Var(name.clone()));
    }
    e
}

fn implies_chain(vars: &[String]) -> Expr {
    let mut e = var(vars, vars.len() - 1);
    for i in (0..vars.len() - 1).rev() {
        e = Expr::implies(var(vars, i), e);
    }
    e
}

fn equiv_chain(vars: &[String]) -> Expr {
    let mut e = Expr::equiv(var(vars, 0), var(vars, 1));
    for i in 1..vars.len() - 1 {
        e = Expr::and(e, Expr::equiv(var(vars, i), var(vars, i + 1)));
    }
    e
}

fn majority3(vars: &[String]) -> Expr {
    let a = var(vars, 0);
    let b = var(vars, 1);
    let c = var(vars, 2);
    Expr::or(
        Expr::or(Expr::and(a.clone(), b.clone()), Expr::and(a, c.clone())),
        Expr::and(b, c),
    )
}

fn reachable(mdd: &Mdd, root: trit_mdd::NodeId) -> usize {
    let mut seen = HashSet::new();
    let mut stack = vec![root];
    let mut count = 0usize;
    while let Some(id) = stack.pop() {
        if Mdd::is_terminal(id) || !seen.insert(id) {
            continue;
        }
        count += 1;
        for digit in 0..mdd.arity(id) as u32 {
            if let Some(child) = mdd.child(id, digit) {
                stack.push(child);
            }
        }
    }
    count
}

fn mdd_nodes(vars: &[String], expr: &Expr) -> usize {
    let mut mdd = Mdd::new(Packing::ternary(vars.to_vec()).expect("packing"), LIMIT);
    let root = mdd
        .build_expr(expr, Algebra::Kleene)
        .expect("MDD 构建不应超预算");
    reachable(&mdd, root)
}

fn request<'a>(order: Option<&'a [String]>) -> BddRequest<'a> {
    BddRequest {
        order,
        limits: BddLimits::default(),
    }
}

/// 完整三值函数的两半节点数（默认首次出现顺序，无合法域守卫）。
fn bdd_full(expr: &Expr, alg: Algebra) -> usize {
    let binary = HashSet::new();
    function_bdd_nodes(expr, alg, &binary, &request(None))
        .expect("BDD 编码不应超预算")
        .total_nodes
}

/// 四种静态序里完整函数节点数最少的那个（最强静态 BDD 基线）。
fn bdd_best(expr: &Expr, alg: Algebra) -> (usize, VarOrder) {
    let binary = HashSet::new();
    let mut best: Option<(usize, VarOrder)> = None;
    for order in [
        VarOrder::Appearance,
        VarOrder::Reverse,
        VarOrder::FrequencyDesc,
        VarOrder::FrequencyAsc,
    ] {
        let ordered = order_variables(expr, expr, order);
        let nodes = function_bdd_nodes(expr, alg, &binary, &request(Some(&ordered)))
            .expect("BDD 编码不应超预算")
            .total_nodes;
        if best.is_none_or(|(current, _)| nodes < current) {
            best = Some((nodes, order));
        }
    }
    best.expect("至少尝试一种排序")
}

fn time_mdd_bdd(vars: &[String], expr: &Expr, alg: Algebra) -> (f64, f64) {
    let mut bench = Bench::new(1);
    bench.add("mdd", || black_box(mdd_nodes(vars, expr)) as u64);
    bench.add("bdd", || black_box(bdd_full(expr, alg)) as u64);
    let out = bench.measure(ROUNDS);
    (out[0].1.median_ns / 1000.0, out[1].1.median_ns / 1000.0)
}

fn main() {
    println!(
        "{:<14} {:>3} {:>9} {:>9} {:>10} {:>11} {:>11} {:>11}",
        "family", "n", "mdd_nodes", "bdd_nodes", "bdd_best", "best_order", "mdd_us", "bdd_us"
    );
    let families: [(&str, Builder); 6] = [
        ("and_chain", and_chain),
        ("or_chain", or_chain),
        ("xor_chain", xor_chain),
        ("implies_chain", implies_chain),
        ("equiv_chain", equiv_chain),
        ("majority3", majority3),
    ];
    for (name, build) in families {
        let sizes: &[usize] = if name == "majority3" {
            &[3]
        } else {
            &[4, 6, 8, 10, 12]
        };
        for &n in sizes {
            let vars = vars_of(n);
            let expr = build(&vars);
            let mdd = mdd_nodes(&vars, &expr);
            let bdd = bdd_full(&expr, Algebra::Kleene);
            let (best, order) = bdd_best(&expr, Algebra::Kleene);
            let (mdd_us, bdd_us) = time_mdd_bdd(&vars, &expr, Algebra::Kleene);
            println!(
                "{name:<14} {n:>3} {mdd:>9} {bdd:>9} {best:>10} {:>11} {mdd_us:>11.1} {bdd_us:>11.1}",
                order.as_str()
            );
        }
    }

    // 三种代数语义下的同一批函数（完整函数口径 + 四种静态序最优）。
    println!();
    println!(
        "{:<12} {:<14} {:>3} {:>9} {:>9} {:>10}",
        "alg", "family", "n", "mdd_nodes", "bdd_nodes", "bdd_best"
    );
    let algebras = [
        ("kleene", Algebra::Kleene),
        ("lukasiewicz", Algebra::Lukasiewicz),
        ("bochvar", Algebra::Bochvar),
    ];
    let algebra_families: [(&str, Builder); 4] = [
        ("implies_chain", implies_chain),
        ("equiv_chain", equiv_chain),
        ("xor_chain", xor_chain),
        ("majority3", majority3),
    ];
    for (alg_name, alg) in algebras {
        for (name, build) in algebra_families {
            let n = if name == "majority3" { 3 } else { 8 };
            let vars = vars_of(n);
            let expr = build(&vars);
            let mdd = mdd_nodes(&vars, &expr);
            let bdd = bdd_full(&expr, alg);
            let (best, _) = bdd_best(&expr, alg);
            println!("{alg_name:<12} {name:<14} {n:>3} {mdd:>9} {bdd:>9} {best:>10}");
        }
    }

    // 等价判定 + 反例提取：两个引擎同题计时，结论必须一致。
    println!();
    println!(
        "{:<22} {:>7} {:>9} {:>9} {:>8} {:>8} {:>11} {:>11}",
        "pair", "verdict", "mdd_nodes", "bdd_nodes", "mdd_wit", "bdd_wit", "mdd_us", "bdd_us"
    );
    let v8 = vars_of(8);
    let v3 = vars_of(3);
    let m = majority3(&v3);
    let m_swap = Expr::or(
        Expr::or(
            Expr::and(var(&v3, 1), var(&v3, 2)),
            Expr::and(var(&v3, 0), var(&v3, 2)),
        ),
        Expr::and(var(&v3, 0), var(&v3, 1)),
    );
    let pairs: Vec<(&str, Expr, Expr)> = vec![
        ("and_vs_or_8", and_chain(&v8), or_chain(&v8)),
        ("and_left_vs_right_8", and_chain(&v8), and_chain_right(&v8)),
        ("implies_vs_and_8", implies_chain(&v8), and_chain(&v8)),
        ("majority3_swap", m, m_swap),
    ];
    let cfg = Config {
        max_vars: 16,
        max_nodes: LIMIT,
        group: 1,
        max_verify_points: 200_000,
    };
    let binary: HashSet<String> = HashSet::new();
    for (name, a, b) in pairs {
        let mut bench = Bench::new(1);
        bench.add("mdd", || {
            match decide_equiv(&a, &b, Algebra::Kleene, &cfg) {
                Ok(decision) => match decision {
                    Decision::Equivalent { nodes } | Decision::Differ { nodes, .. } => nodes as u64,
                },
                Err(_) => u64::MAX,
            }
        });
        bench.add("bdd", || {
            match equivalent_bdd_with(&a, &b, Algebra::Kleene, &binary, &request(None)) {
                Ok(verdict) => verdict.nodes as u64,
                Err(_) => u64::MAX,
            }
        });
        let out = bench.measure(ROUNDS);
        let decision = decide_equiv(&a, &b, Algebra::Kleene, &cfg).expect("MDD 判定");
        let verdict = equivalent_bdd_with(&a, &b, Algebra::Kleene, &binary, &request(None))
            .expect("BDD 判定");
        let (mdd_eq, mdd_nodes, mdd_wit) = match decision {
            Decision::Equivalent { nodes } => (true, nodes, false),
            Decision::Differ { nodes, .. } => (false, nodes, true),
        };
        assert_eq!(
            mdd_eq, verdict.result.equivalent,
            "{name}: MDD 与 BDD 结论不一致"
        );
        println!(
            "{name:<22} {:>7} {mdd_nodes:>9} {:>9} {mdd_wit:>8} {:>8} {:>11.1} {:>11.1}",
            if mdd_eq { "equiv" } else { "differ" },
            verdict.nodes,
            verdict.result.counterexample.is_some(),
            out[0].1.median_ns / 1000.0,
            out[1].1.median_ns / 1000.0,
        );
    }
}
