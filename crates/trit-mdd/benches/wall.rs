//! 指数墙：随机三值函数的规范 MDD（radix-3） vs 同一函数的双导轨 BDD
//! vs 任意 `2n` 位布尔函数的 BDD（二进制最坏情形基线）。
//!
//! 三列节点数都是**真值表直接构造**（与 `trit-mdd` / `trit-bdd` 的表达式路径
//! 共用同一规范图定义，见 `trit-bdd::function`）；同一 seed 生成同一张表。
//!
//! 运行：`cargo bench -p trit-mdd --bench wall`
//! 不设阈值：墙钟受机器影响，只给同机可复算的读数。

use std::collections::HashSet;
use std::hint::black_box;

use trit_bdd::{boolean_bdd_nodes_from_table, function_bdd_nodes_from_table};
use trit_bench::{Bench, SeedRng};
use trit_core::value::Ternary;
use trit_mdd::{Mdd, Packing};

const LIMIT: usize = 2_000_000;

fn vars_of(n: usize) -> Vec<String> {
    (0..n).map(|i| format!("x{i}")).collect()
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

fn mdd_nodes(vars: &[String], values: &[Ternary]) -> usize {
    let packing = Packing::ternary(vars.to_vec()).expect("packing");
    let mut mdd = Mdd::new(packing, LIMIT);
    let root = mdd.from_truth_table(values).expect("MDD 构建不应超预算");
    reachable(&mdd, root)
}

fn main() {
    println!(
        "{:>2} {:>9} {:>10} {:>9} {:>7} {:>7} {:>9} {:>9} {:>10} {:>10} {:>10}",
        "n",
        "3^n",
        "4^n",
        "mdd",
        "bdd_t",
        "bdd_u",
        "bdd_all",
        "bin_bdd",
        "mdd_us",
        "bdd_us",
        "bin_us"
    );
    for &n in &[4usize, 6, 8, 10, 12] {
        let count = 3usize.pow(n as u32);
        let pow4 = 4usize.pow(n as u32);
        let vars = vars_of(n);
        let mut rng = SeedRng::new(0x77aa_0000 + n as u64);
        let values: Vec<Ternary> = (0..count)
            .map(|_| match rng.below(3) {
                0 => Ternary::False,
                1 => Ternary::Unknown,
                _ => Ternary::True,
            })
            .collect();
        let mdd = mdd_nodes(&vars, &values);
        let bdd = function_bdd_nodes_from_table(&vars, &values).expect("表长度");

        // 二进制最坏情形：2n 位独立布尔变量的随机真值表（4^n 项）。
        // n = 12 时 4^12 = 16.7M 项，表本身太大，不跑（文档写明）。
        let mut bin_input: Option<(Vec<String>, Vec<bool>)> = None;
        let mut bin_nodes: Option<usize> = None;
        if n <= 10 {
            let bits_len = 1usize << (2 * n);
            let mut brng = SeedRng::new(0xbeef_0000 + n as u64);
            let bvars = vars_of(2 * n);
            let bits: Vec<bool> = (0..bits_len).map(|_| brng.below(2) == 1).collect();
            bin_nodes = Some(boolean_bdd_nodes_from_table(&bvars, &bits).expect("表长度"));
            bin_input = Some((bvars, bits));
        }

        let rounds = if n >= 12 { 5 } else { 9 };
        let mut bench = Bench::new(1);
        bench.add("mdd", || black_box(mdd_nodes(&vars, &values)) as u64);
        bench.add("bdd", || {
            let got = function_bdd_nodes_from_table(&vars, &values).expect("表长度");
            black_box(got.total_nodes) as u64
        });
        if let Some((bvars, bits)) = &bin_input {
            bench.add("bin", move || {
                let got = boolean_bdd_nodes_from_table(bvars, bits).expect("表长度");
                black_box(got) as u64
            });
        }

        let out = bench.measure(rounds);
        let mdd_us = out[0].1.median_ns / 1000.0;
        let bdd_us = out[1].1.median_ns / 1000.0;
        let bin_us = bin_nodes.map(|_| out[2].1.median_ns / 1000.0);
        let bin_nodes = bin_nodes.map_or_else(|| "-".to_string(), |v| v.to_string());
        let bin_time = bin_us.map_or_else(|| "-".to_string(), |v| format!("{v:.1}"));
        println!(
            "{n:>2} {count:>9} {pow4:>10} {mdd:>9} {:>7} {:>7} {:>9} {bin_nodes:>9} {mdd_us:>10.1} {bdd_us:>10.1} {bin_time:>10}",
            bdd.true_nodes, bdd.unknown_nodes, bdd.total_nodes
        );
    }
}
