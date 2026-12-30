//! radix 打包宽度扫参：`Packing::packed(vars, group)`，`group = 1 / 2 / 3`
//! 对应层基数 3 / 9 / 27。读三样：可达节点数、节点存储字节、建图耗时。
//!
//! 字节口径：`Node { level: u32, children: Box<[NodeId]> }` 的负载
//! `24 + 4 × 层基数`（4 级别 + 4 填充 + 16 胖指针 + 子指针数组），按可达节点求和；
//! 不含哈希 cons 表与分配器头。
//!
//! 运行：`cargo bench -p trit-mdd --bench radix`
//! 不设阈值：墙钟受机器影响，只给同机可复算的读数。

use std::collections::HashSet;
use std::hint::black_box;

use trit_bench::Bench;
use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_mdd::{Mdd, Packing};

const LIMIT: usize = 2_000_000;
const ROUNDS: usize = 11;
const ALG: Algebra = Algebra::Kleene;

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

fn reachable_and_bytes(mdd: &Mdd, root: trit_mdd::NodeId) -> (usize, usize) {
    let mut seen = HashSet::new();
    let mut stack = vec![root];
    let mut count = 0usize;
    let mut bytes = 0usize;
    while let Some(id) = stack.pop() {
        if Mdd::is_terminal(id) || !seen.insert(id) {
            continue;
        }
        count += 1;
        let arity = mdd.arity(id);
        bytes += 24 + 4 * arity;
        for digit in 0..arity as u32 {
            if let Some(child) = mdd.child(id, digit) {
                stack.push(child);
            }
        }
    }
    (count, bytes)
}

fn build(vars: &[String], expr: &Expr, group: usize) -> (usize, usize) {
    let packing = Packing::packed(vars.to_vec(), group).expect("packing");
    let mut mdd = Mdd::new(packing, LIMIT);
    let root = mdd.build_expr(expr, ALG).expect("MDD 构建不应超预算");
    reachable_and_bytes(&mdd, root)
}

fn main() {
    println!(
        "{:<14} {:>3} {:>5} {:>5} {:>9} {:>9} {:>12}",
        "family", "n", "group", "radix", "nodes", "bytes", "med_us"
    );
    let families: [(&str, Builder); 6] = [
        ("and_chain", and_chain),
        ("or_chain", or_chain),
        ("xor_chain", xor_chain),
        ("implies_chain", implies_chain),
        ("equiv_chain", equiv_chain),
        ("majority3", majority3),
    ];
    let groups = [(1usize, 3usize), (2, 9), (3, 27)];
    for (name, builder) in families {
        let sizes: &[usize] = if name == "majority3" {
            &[3]
        } else {
            &[6, 10, 12]
        };
        for &n in sizes {
            let vars = vars_of(n);
            let expr = builder(&vars);
            let mut bench = Bench::new(1);
            let mut reads = Vec::new();
            for &(group, _) in &groups {
                let (nodes, bytes) = build(&vars, &expr, group);
                reads.push((nodes, bytes));
                let (v, e) = (&vars, &expr);
                bench.add(format!("g{group}"), move || {
                    let (nodes, _) = build(v, e, group);
                    black_box(nodes) as u64
                });
            }
            let out = bench.measure(ROUNDS);
            for (index, &(group, radix)) in groups.iter().enumerate() {
                let (nodes, bytes) = reads[index];
                println!(
                    "{name:<14} {n:>3} {group:>5} {radix:>5} {nodes:>9} {bytes:>9} {:>12.1}",
                    out[index].1.median_ns / 1000.0
                );
            }
        }
    }
}
