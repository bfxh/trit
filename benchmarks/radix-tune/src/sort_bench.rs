//! LSD 基数排序位宽扫参：N × bits ∈ {1..16} 与 `sort_unstable` 基线。

use std::time::Instant;

use trit_bench::SeedRng;

use crate::radix_sort::{pass_count, sort_u32};

const SIZES: &[usize] = &[
    1 << 10,
    1 << 12,
    1 << 14,
    1 << 16,
    1 << 18,
    1 << 20,
    1 << 22,
    1 << 24,
    1 << 25,
    1 << 26,
];

fn rounds_for(n: usize) -> usize {
    match n {
        0..=4096 => 21,
        4097..=262_144 => 15,
        262_145..=1_048_576 => 11,
        1_048_577..=4_194_304 => 7,
        4_194_305..=16_777_216 => 5,
        16_777_217..=33_554_432 => 4,
        _ => 3,
    }
}

fn make_keys(n: usize, seed: u64) -> Vec<u32> {
    let mut rng = SeedRng::new(seed);
    (0..n).map(|_| (rng.next_u64() >> 32) as u32).collect()
}

fn median(samples: &mut [f64]) -> f64 {
    samples.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    samples[samples.len() / 2]
}

fn checksum(values: &[u32]) -> u64 {
    values
        .iter()
        .fold(0u64, |acc, &v| acc.wrapping_add(v as u64))
}

fn verify_sorted(values: &[u32], label: &str, n: usize, bits: Option<u32>) {
    let ok = values.windows(2).all(|pair| pair[0] <= pair[1]);
    assert!(ok, "排序结果未有序: N={n} {label} bits={bits:?}");
}

pub fn run(only: Option<usize>) {
    println!("== RADIX-SORT u32 LSD (n, bits, passes, median_us, min_us, ns_per_key) ==");
    for &n in SIZES.iter().filter(|&&n| only.is_none_or(|want| want == n)) {
        let input = make_keys(
            n,
            0x9E37_79B9_7F4A_7C15 ^ (n as u64).wrapping_mul(0x0100_0000_01B3),
        );
        let rounds = rounds_for(n);
        let bits_list: Vec<u32> = (1..=16).collect();
        let mut samples: Vec<Vec<f64>> = vec![Vec::with_capacity(rounds); bits_list.len() + 1];
        let mut work = vec![0u32; n];
        let mut scratch = vec![0u32; n];
        let mut counts = vec![0u32; 1 << 16];
        // 预热点：让每档候选各跑一次不计时的排序，页表/分支预测/频率先进入稳态。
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
                let _ = checksum(&work);
                if round == 0 {
                    match passes {
                        Some(count) => {
                            assert_eq!(count, pass_count(bits_list[index]));
                            verify_sorted(&work, "radix", n, Some(bits_list[index]));
                        }
                        None => verify_sorted(&work, "std", n, None),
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
        let _ = best_index;
        println!("# N={n} rounds={rounds}");
        for (bits, passes, med, min) in rows {
            println!(
                "sort n={n} bits={bits} passes={passes} med_us={med:.2} min_us={min:.2} ns_per_key={:.3}",
                med * 1000.0 / n as f64
            );
        }
        println!(
            "sort n={n} baseline=std_sort_unstable med_us={baseline_med:.2} ns_per_key={:.3}",
            baseline_med * 1000.0 / n as f64
        );
        let best_bits = bits_list[best_index];
        let ratio = baseline_med / best_med;
        println!(
            "best_sort n={n} bits={best_bits} passes={} med_us={best_med:.2} speedup_vs_std={ratio:.2}",
            pass_count(best_bits)
        );
        drop(input);
    }
}
