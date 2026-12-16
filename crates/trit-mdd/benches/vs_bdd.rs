//! 对撞基准：三值原生 MDD（radix-3） vs 双轨 BDD（2 bit/trit）。
//!
//! 同一批 `Expr`、同一语义（Kleene）、同一变量顺序（首次出现），两边各走各的
//! 原生构造路径，然后读三组数：
//!
//! - `mdd_nodes`：MDD 从根可达的节点数（最终规范图规模，终端不计）；
//! - `bdd_nodes`：双导轨编码在合法域上「表达式 = True」的 BDD 节点数
//!   （`quantify_bdd_with` 空量化；含合法域守卫，`trit-bdd` 的公开口径）；
//! - `*_med_us`：`Bench` 交错轮次下「建图 + 数节点」的中位数耗时。
//!
//! 运行：`cargo bench -p trit-mdd --bench vs_bdd`
//!
//! 不设阈值：墙钟受机器影响，只给同机可复算的读数。

use std::collections::HashSet;
use std::hint::black_box;

use trit_bdd::{BddError, BddLimits, BddRequest, Quantifier, quantify_bdd_with};
use trit_bench::{Bench, SeedRng};
use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_mdd::{Mdd, NodeId, Packing};

const LIMIT: usize = 2_000_000;
const ALG: Algebra = Algebra::Kleene;
const ROUNDS: usize = 15;

fn vars_of(n: usize) -> Vec<String> {
    (0..n).map(|i| format!("x{i}")).collect()
}

fn var(vars: &[String], i: usize) -> Expr {
    Expr::Var(vars[i].clone())
}

type Builder = fn(&[String]) -> Expr;

// ---------- 函数族 ----------

fn and_chain(vars: &[String]) -> Expr {
    let mut e = var(vars, 0);
    for name in &vars[1..] {
        e = Expr::and(e, Expr::Var(name.clone()));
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

fn rand_formula(rng: &mut SeedRng, vars: &[String], leaves: usize) -> Expr {
    if leaves <= 1 {
        let v = Expr::Var(vars[rng.below(vars.len())].clone());
        return if rng.below(4) == 0 {
            Expr::logical_not(v)
        } else {
            v
        };
    }
    let left = 1 + rng.below(leaves - 1);
    let a = rand_formula(rng, vars, left);
    let b = rand_formula(rng, vars, leaves - left);
    match rng.below(5) {
        0 => Expr::and(a, b),
        1 => Expr::or(a, b),
        2 => Expr::xor(a, b),
        3 => Expr::implies(a, b),
        _ => Expr::equiv(a, b),
    }
}

// ---------- 两边的读数 ----------

fn reachable(mdd: &Mdd, root: NodeId) -> usize {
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

fn mdd_with(packing: Packing, expr: &Expr) -> usize {
    let mut mdd = Mdd::new(packing, LIMIT);
    let root = mdd.build_expr(expr, ALG).expect("MDD 构建不应超预算");
    reachable(&mdd, root)
}

fn mdd_nodes(vars: &[String], expr: &Expr) -> usize {
    mdd_with(Packing::ternary(vars.to_vec()).expect("packing"), expr)
}

fn mdd_nodes_radix9(vars: &[String], expr: &Expr) -> usize {
    mdd_with(Packing::packed(vars.to_vec(), 2).expect("packing"), expr)
}

fn mdd_nodes_binary(vars: &[String], expr: &Expr) -> usize {
    let mask = vec![true; vars.len()];
    mdd_with(
        Packing::new(vars.to_vec(), &mask, 1).expect("packing"),
        expr,
    )
}

fn bdd_nodes_with(
    expr: &Expr,
    vars: &[String],
    binary: &HashSet<String>,
) -> Result<usize, BddError> {
    let request = BddRequest {
        order: Some(vars),
        limits: BddLimits::default(),
    };
    let quantified = quantify_bdd_with(expr, &[], Quantifier::Exists, ALG, binary, &request)?;
    Ok(quantified.nodes())
}

fn bdd_nodes(expr: &Expr, vars: &[String]) -> Result<usize, BddError> {
    bdd_nodes_with(expr, vars, &HashSet::new())
}

/// 交错测「建图 + 数节点」的中位耗时（纳秒）：MDD(radix-3) / BDD / MDD(radix-9)。
fn time_pair(expr: &Expr, vars: &[String]) -> (f64, f64, f64) {
    let mut bench = Bench::new(1);
    bench.add("mdd", || black_box(mdd_nodes(vars, expr)) as u64);
    bench.add("bdd", || match bdd_nodes(expr, vars) {
        Ok(nodes) => black_box(nodes) as u64,
        Err(_) => u64::MAX,
    });
    bench.add("mdd9", || black_box(mdd_nodes_radix9(vars, expr)) as u64);
    let out = bench.measure(ROUNDS);
    (out[0].1.median_ns, out[1].1.median_ns, out[2].1.median_ns)
}

fn main() {
    println!(
        "{:<14} {:>3} {:>10} {:>10} {:>10} {:>12} {:>12} {:>12}",
        "family",
        "n",
        "mdd_nodes",
        "bdd_nodes",
        "mdd9_nodes",
        "mdd_med_us",
        "bdd_med_us",
        "mdd9_med_us"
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
            let bdd = match bdd_nodes(&expr, &vars) {
                Ok(nodes) => nodes,
                Err(_) => usize::MAX,
            };
            let mdd9 = mdd_nodes_radix9(&vars, &expr);
            let (mdd_ns, bdd_ns, mdd9_ns) = time_pair(&expr, &vars);
            println!(
                "{:<14} {:>3} {:>10} {:>10} {:>10} {:>12.1} {:>12.1} {:>12.1}",
                name,
                n,
                mdd,
                bdd,
                mdd9,
                mdd_ns / 1000.0,
                bdd_ns / 1000.0,
                mdd9_ns / 1000.0
            );
        }
    }

    // 随机公式族：同一 (n, leaves) 下 20 个种子，报中位数。
    for &(n, leaves) in &[(5usize, 8usize), (6, 12), (8, 12), (10, 16)] {
        let vars = vars_of(n);
        let mut mdd_reads = Vec::new();
        let mut bdd_reads = Vec::new();
        let mut mdd_times = Vec::new();
        let mut bdd_times = Vec::new();
        let mut mdd9_times = Vec::new();
        for seed in 1..=20u64 {
            let mut rng = SeedRng::new(seed);
            let expr = rand_formula(&mut rng, &vars, leaves);
            mdd_reads.push(mdd_nodes(&vars, &expr) as f64);
            bdd_reads.push(match bdd_nodes(&expr, &vars) {
                Ok(nodes) => nodes as f64,
                Err(_) => f64::NAN,
            });
            let (mdd_ns, bdd_ns, mdd9_ns) = time_pair(&expr, &vars);
            mdd_times.push(mdd_ns / 1000.0);
            bdd_times.push(bdd_ns / 1000.0);
            mdd9_times.push(mdd9_ns / 1000.0);
        }
        println!(
            "{:<14} {:>3} {:>10.0} {:>10.0} {:>10} {:>12.1} {:>12.1} {:>12.1}  (leaves={})",
            "random",
            n,
            median(&mut mdd_reads),
            median(&mut bdd_reads),
            "-",
            median(&mut mdd_times),
            median(&mut bdd_times),
            median(&mut mdd9_times),
            leaves
        );
    }

    // 负结果对照：变量全标记为二值。双轨 BDD 退成普通布尔 BDD（只建 t 导轨），
    // MDD 也按 radix-2 打包——这时「三值原生」的第三分支不存在，看两边是否趋同。
    println!();
    println!(
        "{:<14} {:>3} {:>10} {:>10} {:>12} {:>12}",
        "binary-domain", "n", "mdd_nodes", "bdd_nodes", "mdd_med_us", "bdd_med_us"
    );
    let cases: [(&str, Builder, usize); 4] = [
        ("and_chain", and_chain, 12),
        ("implies_chain", implies_chain, 12),
        ("equiv_chain", equiv_chain, 12),
        ("majority3", majority3, 3),
    ];
    for (name, build, n) in cases {
        let vars = vars_of(n);
        let expr = build(&vars);
        let binary: HashSet<String> = vars.iter().cloned().collect();
        let mdd = mdd_nodes_binary(&vars, &expr);
        let bdd = match bdd_nodes_with(&expr, &vars, &binary) {
            Ok(nodes) => nodes,
            Err(_) => usize::MAX,
        };
        let (mdd_ns, bdd_ns) = time_pair_binary(&expr, &vars, &binary);
        println!(
            "{:<14} {:>3} {:>10} {:>10} {:>12.1} {:>12.1}",
            name,
            n,
            mdd,
            bdd,
            mdd_ns / 1000.0,
            bdd_ns / 1000.0
        );
    }
}

/// 二值域对照的计时：MDD（radix-2 打包） vs 双轨 BDD（变量全二值，只建 t 导轨）。
fn time_pair_binary(expr: &Expr, vars: &[String], binary: &HashSet<String>) -> (f64, f64) {
    let mut bench = Bench::new(1);
    bench.add("mdd", || black_box(mdd_nodes_binary(vars, expr)) as u64);
    bench.add("bdd", || match bdd_nodes_with(expr, vars, binary) {
        Ok(nodes) => black_box(nodes) as u64,
        Err(_) => u64::MAX,
    });
    let out = bench.measure(ROUNDS);
    (out[0].1.median_ns, out[1].1.median_ns)
}

fn median(values: &mut [f64]) -> f64 {
    let finite: Vec<f64> = values.iter().copied().filter(|v| v.is_finite()).collect();
    if finite.is_empty() {
        return f64::NAN;
    }
    let mut sorted = finite;
    sorted.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    sorted[sorted.len() / 2]
}
