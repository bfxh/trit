//! LSD 基数排序在倾斜/重复/有序输入上的位宽扫参。
//!
//! 分布：
//! - `uniform`：均匀随机 u32（对照）；
//! - `few16`：只有 16 个不同键，随机重复；
//! - `hot80`：80% 的键来自 16 个热点键，20% 均匀随机；
//! - `sorted` / `reverse`：均匀随机键升序/降序排列；
//! - `equal`：全部键相同。
//!
//! 口径与 `sort_bench` 相同：复制输入在计时外，计时段只含直方图、前缀和、重排；
//! 基线是 `slice::sort_unstable()`；输入分布生成/预排序在计时外。

use std::time::Instant;

use trit_bench::SeedRng;

use crate::radix_sort::{pass_count, sort_u32};

const SIZES: &[usize] = &[1 << 14, 1 << 18, 1 << 20, 1 << 22, 1 << 26];
pub const DISTRIBUTIONS: &[&str] = &["uniform", "few16", "hot80", "sorted", "reverse", "equal"];

fn rounds_for(n: usize) -> usize {
    match n {
        0..=4096 => 21,
        4097..=262_144 => 15,
        262_145..=1_048_576 => 11,
        1_048_577..=4_194_304 => 7,
        _ => 3,
    }
}

fn mix(mut x: u32) -> u32 {
    x ^= x >> 16;
    x = x.wrapping_mul(0x7feb_352d);
    x ^= x >> 15;
    x = x.wrapping_mul(0x846c_a68b);
    x ^ (x >> 16)
}

fn palette() -> [u32; 16] {
    let mut out = [0u32; 16];
    for (i, slot) in out.iter_mut().enumerate() {
        *slot = mix(0x9e37_79b9u32.wrapping_add((i as u32).wrapping_mul(0x0101_0101)));
    }
    out
}

fn make_keys(n: usize, dist: &str, seed: u64) -> Vec<u32> {
    let mut rng = SeedRng::new(seed);
    match dist {
        "uniform" => (0..n).map(|_| (rng.next_u64() >> 32) as u32).collect(),
        "few16" => {
            let p = palette();
            (0..n).map(|_| p[(rng.next_u64() & 15) as usize]).collect()
        }
        "hot80" => {
            let p = palette();
            (0..n)
                .map(|_| {
                    if rng.next_u64() % 100 < 80 {
                        p[(rng.next_u64() & 15) as usize]
                    } else {
                        (rng.next_u64() >> 32) as u32
                    }
                })
                .collect()
        }
        "sorted" => {
            let mut keys: Vec<u32> = (0..n).map(|_| (rng.next_u64() >> 32) as u32).collect();
            keys.sort_unstable();
            keys
        }
        "reverse" => {
            let mut keys: Vec<u32> = (0..n).map(|_| (rng.next_u64() >> 32) as u32).collect();
            keys.sort_unstable();
            keys.reverse();
            keys
        }
        "equal" => vec![0xa5a5_5a5a; n],
        other => panic!("未知分布: {other}"),
    }
}

fn median(samples: &mut [f64]) -> f64 {
    samples.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    samples[samples.len() / 2]
}

fn verify_sorted(values: &[u32], label: &str, n: usize, bits: Option<u32>) {
    let ok = values.windows(2).all(|pair| pair[0] <= pair[1]);
    assert!(ok, "排序结果未有序: N={n} {label} bits={bits:?}");
}

pub fn run(only: Option<usize>, filter: Option<&str>) {
    if let Some(name) = filter {
        assert!(
            DISTRIBUTIONS.contains(&name),
            "未知分布 {name}；可选: {}",
            DISTRIBUTIONS.join("/")
        );
    }
    println!(
        "== RADIX-SORT u32 LSD distribution sweep (dist, n, bits, passes, median_us, min_us, ns_per_key) =="
    );
    for &dist in DISTRIBUTIONS {
        if filter.is_some_and(|want| want != dist) {
            continue;
        }
        for &n in SIZES.iter().filter(|&&n| only.is_none_or(|want| want == n)) {
            let seed =
                0x9e37_79b9_7f4a_7c15 ^ (n as u64).wrapping_mul(0x0100_0000_01b3) ^ 0x51ed_270b;
            let input = make_keys(n, dist, seed);
            let rounds = rounds_for(n);
            let bits_list: Vec<u32> = (1..=16).collect();
            let mut samples: Vec<Vec<f64>> = vec![Vec::with_capacity(rounds); bits_list.len() + 1];
            let mut work = vec![0u32; n];
            let mut scratch = vec![0u32; n];
            let mut counts = vec![0u32; 1 << 16];
            for &bits in &bits_list {
                work.copy_from_slice(&input);
                let _ = sort_u32(&mut work, &mut scratch, bits, &mut counts);
            }
            for round in 0..rounds {
                let candidates = bits_list.len() + 1;
                for step in 0..candidates {
                    let index = (round * 7 + step) % candidates;
                    work.copy_from_slice(&input);
                    let start = Instant::now();
                    let passes = if index < bits_list.len() {
                        Some(sort_u32(
                            &mut work,
                            &mut scratch,
                            bits_list[index],
                            &mut counts,
                        ))
                    } else {
                        work.sort_unstable();
                        None
                    };
                    let elapsed_us = start.elapsed().as_secs_f64() * 1e6;
                    if round == 0 {
                        match passes {
                            Some(count) => {
                                assert_eq!(count, pass_count(bits_list[index]));
                                verify_sorted(&work, dist, n, Some(bits_list[index]));
                            }
                            None => verify_sorted(&work, dist, n, None),
                        }
                    }
                    samples[index].push(elapsed_us);
                }
            }
            let baseline_med = median(&mut samples[bits_list.len()]);
            let mut best_index = 0usize;
            let mut best_med = f64::INFINITY;
            let mut rows: Vec<(u32, usize, f64, f64)> = Vec::new();
            for (index, &bits) in bits_list.iter().enumerate() {
                let mut values = samples[index].clone();
                let med = median(&mut values);
                let min = values.first().copied().unwrap_or(med);
                if med < best_med {
                    best_med = med;
                    best_index = index;
                }
                rows.push((bits, pass_count(bits), med, min));
            }
            println!("# dist={dist} N={n} rounds={rounds}");
            for (bits, passes, med, min) in rows {
                println!(
                    "dist_sort dist={dist} n={n} bits={bits} passes={passes} med_us={med:.2} min_us={min:.2} ns_per_key={:.3}",
                    med * 1000.0 / n as f64
                );
            }
            println!(
                "dist_sort dist={dist} n={n} baseline=std_sort_unstable med_us={baseline_med:.2} ns_per_key={:.3}",
                baseline_med * 1000.0 / n as f64
            );
            let best_bits = bits_list[best_index];
            let ratio = baseline_med / best_med;
            println!(
                "best_dist_sort dist={dist} n={n} bits={best_bits} passes={} med_us={best_med:.2} speedup_vs_std={ratio:.2}",
                pass_count(best_bits)
            );
            drop(input);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::HashSet;

    #[test]
    fn distributions_have_declared_shape() {
        let n = 4096usize;
        let seed = 0x1234_5678;
        let uniform = make_keys(n, "uniform", seed);
        assert_eq!(uniform.len(), n);
        assert!(uniform.iter().collect::<HashSet<_>>().len() > n / 2);

        let few = make_keys(n, "few16", seed);
        let distinct: HashSet<u32> = few.iter().copied().collect();
        assert!(
            (2..=16).contains(&distinct.len()),
            "few16 distinct={}",
            distinct.len()
        );

        let hot = make_keys(n, "hot80", seed);
        let hot_palette: HashSet<u32> = palette().into_iter().collect();
        let hot_mass = hot.iter().filter(|key| hot_palette.contains(key)).count();
        assert!(hot_mass > n * 3 / 4, "hot80 hot_mass={hot_mass}");
        let mut counts = std::collections::HashMap::new();
        for key in &hot {
            *counts.entry(*key).or_insert(0usize) += 1;
        }
        let max_count = counts.values().copied().max().unwrap_or(0);
        assert!(max_count > n / 32, "hot80 max_count={max_count}");

        let sorted = make_keys(n, "sorted", seed);
        assert!(sorted.windows(2).all(|pair| pair[0] <= pair[1]));
        let reverse = make_keys(n, "reverse", seed);
        assert!(reverse.windows(2).all(|pair| pair[0] >= pair[1]));
        let equal = make_keys(n, "equal", seed);
        assert!(equal.iter().all(|&key| key == equal[0]));
    }
}
