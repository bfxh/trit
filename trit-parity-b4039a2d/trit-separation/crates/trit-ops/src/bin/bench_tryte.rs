//! tryte 整表与拆表的建表、查表及完整 GEMV 配对测量。

use std::collections::HashSet;
use std::hint::black_box;
use std::io::Write;
use std::time::Instant;

use trit_ops::bench::ternary_weights;
use trit_ops::gemv::TryteMatrix;
use trit_ops::pool;

const CASES: [&str; 7] = [
    "build_whole",
    "build_split",
    "lookup_whole",
    "lookup_split_map",
    "lookup_split_divmod",
    "full_whole",
    "full_split_map",
];

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.iter().any(|a| a == "--help") {
        println!(
            "bench_tryte [--rows 8192] [--cols 1024] [--threads 8] [--rounds 14] [--batch-ms 20] [--weights random|repeated]"
        );
        return;
    }
    for pair in args.chunks(2) {
        assert_eq!(pair.len(), 2, "选项必须有值");
        assert!(
            [
                "--rows",
                "--cols",
                "--threads",
                "--rounds",
                "--batch-ms",
                "--weights"
            ]
            .contains(&pair[0].as_str()),
            "未知选项：{}",
            pair[0]
        );
    }
    let rows = arg_usize(&args, "--rows", 8192);
    let cols = arg_usize(&args, "--cols", 1024);
    let threads = arg_usize(&args, "--threads", 8);
    let rounds = arg_usize(&args, "--rounds", 14);
    let batch_ms = arg_usize(&args, "--batch-ms", 20);
    let weights = arg_value(&args, "--weights").unwrap_or("random");
    assert!((1..=131_072).contains(&rows));
    assert!((1..=4096).contains(&cols));
    assert!(rows * cols <= 134_217_728);
    assert!((1..=64).contains(&threads));
    assert!((1..=63).contains(&rounds));
    assert!((1..=1000).contains(&batch_ms));
    assert!(weights == "random" || weights == "repeated");
    pool::set_threads(threads);
    compare(rows, cols, threads, rounds, batch_ms, weights);
}

fn compare(
    rows: usize,
    cols: usize,
    threads: usize,
    rounds: usize,
    batch_ms: usize,
    weights: &str,
) {
    let seed = 0x9E37_79B9_7F4A_7C15;
    let trits = if weights == "repeated" {
        vec![ternary_weights(1, cols, seed).remove(0); rows]
    } else {
        ternary_weights(rows, cols, seed)
    };
    let x: Vec<f32> = (0..cols)
        .map(|i| ((i % 29) as f32 - 14.0) * 0.031)
        .collect();
    let reference: Vec<f32> = trits
        .iter()
        .map(|row| row.iter().zip(&x).map(|(t, v)| t.get() as f32 * v).sum())
        .collect();
    let matrix = TryteMatrix::from_rows(&trits, cols);
    let whole = matrix.build_tables(&x);
    let split = matrix.build_tables_split(&x);
    let mut whole_lines = HashSet::new();
    let mut split_lines = HashSet::new();
    for row in &trits {
        for (g, chunk) in row.chunks(5).enumerate() {
            let code = chunk
                .iter()
                .rev()
                .fold(0usize, |c, t| c * 3 + (t.get() as i32 + 1) as usize);
            whole_lines.insert((whole.as_ptr() as usize + 4 * (g * 243 + code)) / 64);
            split_lines.insert((split.as_ptr() as usize + 4 * (g * 36 + code % 9)) / 64);
            split_lines.insert((split.as_ptr() as usize + 4 * (g * 36 + 9 + code / 9)) / 64);
        }
    }
    drop(trits);
    println!(
        "# rows={rows} cols={cols} threads={threads} weights={weights} whole_bytes={} split_bytes={} whole_touched_64B={} split_touched_64B={}",
        whole.len() * 4,
        split.len() * 4,
        whole_lines.len() * 64,
        split_lines.len() * 64,
    );
    drop(whole_lines);
    drop(split_lines);
    let mut out = vec![0.0f32; rows];
    let mut split_map_out = Vec::new();
    for case in 0..5 {
        out.fill(f32::NAN);
        match case {
            0 => matrix.gemv_with_tables(&whole, &mut out),
            1 => matrix.gemv_with_split_tables_map(&split, &mut out),
            2 => matrix.gemv_with_split_tables(&split, &mut out),
            3 => matrix.gemv(&x, &mut out),
            4 => matrix.gemv_split_map(&x, &mut out),
            _ => unreachable!(),
        }
        let mut max_err = 0.0f32;
        for (a, b) in out.iter().zip(&reference) {
            let err = (a - b).abs();
            max_err = max_err.max(err);
            let tolerance = 5e-5 * (cols as f32).sqrt().max(b.abs());
            assert!(a.is_finite() && err <= tolerance, "case={case} err={err}");
        }
        if case == 1 {
            split_map_out.clone_from(&out);
        } else if case == 2 {
            for (a, b) in out.iter().zip(&split_map_out) {
                assert_eq!(a.to_bits(), b.to_bits(), "split map/divmod mismatch");
            }
        }
        println!("# correctness case={case} max_abs_err={max_err:.8}");
    }
    drop(split_map_out);
    drop(reference);
    let mut run = |case| {
        match case {
            0 => {
                let tables = matrix.build_tables(black_box(&x));
                black_box(tables.as_slice());
            }
            1 => {
                let tables = matrix.build_tables_split(black_box(&x));
                black_box(tables.as_slice());
            }
            2 => matrix.gemv_with_tables(black_box(&whole), &mut out),
            3 => matrix.gemv_with_split_tables_map(black_box(&split), &mut out),
            4 => matrix.gemv_with_split_tables(black_box(&split), &mut out),
            5 => matrix.gemv(black_box(&x), &mut out),
            6 => matrix.gemv_split_map(black_box(&x), &mut out),
            _ => unreachable!(),
        }
        black_box(out.as_slice());
    };
    let mut counts = [1usize; 7];
    for (case, count) in counts.iter_mut().enumerate() {
        for _ in 0..3 {
            run(case);
        }
        loop {
            let t = Instant::now();
            for _ in 0..*count {
                run(case);
            }
            let seconds = t.elapsed().as_secs_f64();
            if seconds >= 0.005 || *count >= 32_768 {
                *count = (batch_ms as f64 * 0.001 * *count as f64 / seconds)
                    .ceil()
                    .clamp(1.0, 1_000_000.0) as usize;
                break;
            }
            *count *= 2;
        }
    }
    println!("rows,cols,threads,weights,round,stage,iters,ns");
    let mut history: Vec<Vec<f64>> = (0..7).map(|_| Vec::with_capacity(rounds)).collect();
    for round in 0..rounds {
        for position in 0..7 {
            let case = if round / 7 % 2 == 0 {
                (round + position) % 7
            } else {
                (round + 7 - position) % 7
            };
            run(case);
            let t = Instant::now();
            for _ in 0..counts[case] {
                run(case);
            }
            let ns = t.elapsed().as_secs_f64() * 1e9 / counts[case] as f64;
            history[case].push(ns);
            println!(
                "{rows},{cols},{threads},{weights},{},{},{},{ns:.3}",
                round + 1,
                CASES[case],
                counts[case],
            );
        }
        std::io::stdout().flush().unwrap();
    }
    for (case, samples) in history.iter_mut().enumerate() {
        samples.sort_by(f64::total_cmp);
        let median = (samples[(samples.len() - 1) / 2] + samples[samples.len() / 2]) / 2.0;
        println!(
            "# median stage={} ns={:.3} min={:.3} max={:.3}",
            CASES[case],
            median,
            samples[0],
            samples[samples.len() - 1],
        );
    }
}

fn arg_usize(args: &[String], key: &str, default: usize) -> usize {
    arg_value(args, key).map_or(default, |v| v.parse().expect("选项值必须是非负整数"))
}

fn arg_value<'a>(args: &'a [String], key: &str) -> Option<&'a str> {
    args.iter()
        .position(|a| a == key)
        .map(|i| args.get(i + 1).expect("选项必须有值").as_str())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn random_partial_group() {
        pool::set_threads(1);
        compare(3, 7, 1, 1, 1, "random");
    }

    #[test]
    fn repeated_partial_group() {
        pool::set_threads(1);
        compare(33, 7, 1, 1, 1, "repeated");
    }

    #[test]
    fn numeric_argument_and_default() {
        let args = vec!["--rows".into(), "33".into()];
        assert_eq!(arg_usize(&args, "--rows", 8192), 33);
        assert_eq!(arg_usize(&args, "--cols", 1024), 1024);
    }

    #[test]
    #[should_panic(expected = "选项值必须是非负整数")]
    fn invalid_numeric_argument() {
        arg_usize(&["--rows".into(), "wrong".into()], "--rows", 8192);
    }

    #[test]
    #[should_panic(expected = "选项必须有值")]
    fn missing_argument_value() {
        arg_value(&["--rows".into()], "--rows");
    }
}
