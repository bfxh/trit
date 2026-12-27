//! 固定扇出 trie 的分支因子扫参：每个 N 上扫 `k = 1..=8`（分支 `2/4/.../256`）。

use std::time::Instant;

use crate::trie::{Trie, plan};

const SIZES: &[usize] = &[1 << 10, 1 << 12, 1 << 14, 1 << 16, 1 << 18, 1 << 20];
const MAX_TRIE_BYTES: usize = 1024 * 1024 * 1024;

fn build_rounds_for(n: usize) -> usize {
    match n {
        0..=4096 => 11,
        4097..=65_536 => 7,
        65_537..=262_144 => 5,
        _ => 3,
    }
}

fn query_rounds_for(n: usize) -> usize {
    match n {
        0..=4096 => 15,
        4097..=65_536 => 11,
        65_537..=262_144 => 7,
        _ => 5,
    }
}

fn mix(mut x: u32) -> u32 {
    x ^= x >> 16;
    x = x.wrapping_mul(0x7feb_352d);
    x ^= x >> 15;
    x = x.wrapping_mul(0x846c_a68b);
    x ^ (x >> 16)
}

fn median(samples: &mut [f64]) -> f64 {
    samples.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    samples[samples.len() / 2]
}

pub fn run(only: Option<usize>) {
    println!(
        "== TRIE fixed-fanout sweep (n, k, radix, depth, nodes, bytes, build_us, query_us, query_ns) =="
    );
    for &n in SIZES.iter().filter(|&&n| only.is_none_or(|want| want == n)) {
        let all_keys: Vec<u32> = (0..2 * n).map(|i| mix(i as u32)).collect();
        let keys = &all_keys[..n];
        let probes = &all_keys; // 前 N 命中、后 N 不在树里（mix 是双射）
        let mut best_query: Option<(u32, f64, usize, usize)> = None;
        let mut best_build: Option<(u32, f64)> = None;
        for k in 1..=8u32 {
            let plan = plan(n, k);
            let estimated_bytes = plan.slots.saturating_mul(4);
            if estimated_bytes > MAX_TRIE_BYTES {
                println!(
                    "skip_trie n={n} k={k} radix={} depth={} est_bytes={estimated_bytes}",
                    plan.radix, plan.depth
                );
                continue;
            }
            // 预热点：先建一次丢一次，把分配器/页表进入稳态（不计时）。
            {
                let mut warm = Trie::new(plan.clone());
                for &key in keys {
                    warm.insert(key);
                }
                drop(warm);
            }
            let build_rounds = build_rounds_for(n);
            let mut build_samples = Vec::with_capacity(build_rounds);
            let mut trie: Option<Trie> = None;
            for _ in 0..build_rounds {
                let start = Instant::now();
                let mut built = Trie::new(plan.clone());
                for &key in keys {
                    built.insert(key);
                }
                build_samples.push(start.elapsed().as_secs_f64() * 1e6);
                trie = Some(built);
            }
            let trie = trie.expect("至少建一次");
            let nodes = trie.node_count();
            let bytes = trie.bytes();
            assert!(nodes <= plan.max_nodes, "节点数超过上界: n={n} k={k}");
            let mut probe_sorted = 0usize;
            // 查询预热点：先走一遍不计时探针。
            for &key in probes {
                probe_sorted += usize::from(trie.contains(key));
            }
            assert_eq!(probe_sorted, n, "预热点命中数应等于键数: n={n} k={k}");
            probe_sorted = 0;
            let query_rounds = query_rounds_for(n);
            let mut query_samples = Vec::with_capacity(query_rounds);
            for _ in 0..query_rounds {
                let start = Instant::now();
                let mut hits = 0usize;
                for &key in probes {
                    if trie.contains(key) {
                        hits += 1;
                    }
                }
                query_samples.push(start.elapsed().as_secs_f64() * 1e6);
                probe_sorted = hits;
            }
            assert_eq!(probe_sorted, n, "命中数应等于键数: n={n} k={k}");
            let build_med = median(&mut build_samples);
            let query_med = median(&mut query_samples);
            println!(
                "trie n={n} k={k} radix={} depth={} nodes={nodes} bytes={bytes} build_us={build_med:.2} query_us={query_med:.2} query_ns={:.2} build_ns_per_key={:.1} bytes_per_key={:.1}",
                plan.radix,
                plan.depth,
                query_med * 1000.0 / (2 * n) as f64,
                build_med * 1000.0 / n as f64,
                bytes as f64 / n as f64
            );
            let replace_query = best_query.is_none_or(|(_, best, _, _)| query_med < best);
            if replace_query {
                best_query = Some((k, query_med, plan.radix, plan.depth));
            }
            let replace_build = best_build.is_none_or(|(_, best)| build_med < best);
            if replace_build {
                best_build = Some((k, build_med));
            }
            drop(trie);
        }
        if let Some((k, query_us, radix, depth)) = best_query {
            println!(
                "best_trie_query n={n} k={k} radix={radix} depth={depth} query_us={query_us:.2}"
            );
        }
        if let Some((k, build_us)) = best_build {
            println!("best_trie_build n={n} k={k} build_us={build_us:.2}");
        }
        drop(all_keys);
    }
}
