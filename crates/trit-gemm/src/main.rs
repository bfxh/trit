//! `trit-gemm` 命令行：`bench` 打吞吐、`check` 做一次自检。
//!
//! 读数口径：`ns/MAC` = 墙钟时间 ÷ (`m·n·k`)，加速比 = 标量三重循环 ÷ 位并行。
//! 标量基线就是 [`trit_gemm::gemm_naive`]，不是「理论上更快的 BLAS」——本 crate
//! 要回答的是「位并行把同一份三值数据算完快多少」。

use std::hint::black_box;
use std::time::{Duration, Instant};

use trit_gemm::{gemm, gemm_naive, gemm_packed_threads, pack_cols, pack_rows};

fn main() {
    let mut args = std::env::args().skip(1);
    match args.next().as_deref() {
        Some("bench") => {
            let n = args
                .next()
                .and_then(|value| value.parse::<usize>().ok())
                .unwrap_or(256);
            bench(n);
        }
        Some("sweep") => {
            let n = args
                .next()
                .and_then(|value| value.parse::<usize>().ok())
                .unwrap_or(512);
            sweep(n);
        }
        Some("check") | None => check(),
        Some(other) => {
            eprintln!("未知子命令 {other}：只支持 `bench [n]` 与 `check`");
            std::process::exit(2);
        }
    }
}

fn check() {
    let (m, n, k) = (5, 7, 130);
    let a = trits(m * k, 7);
    let b = trits(k * n, 11);
    let fast = gemm(m, n, k, &a, &b).expect("合法");
    let slow = gemm_naive(m, n, k, &a, &b).expect("合法");
    if fast == slow {
        println!("OK 位并行 = 标量：{m}×{n}×{k}，{} 个输出", fast.len());
    } else {
        println!("FAIL 位并行与标量不一致");
        std::process::exit(1);
    }
}

fn bench(n: usize) {
    let a = trits(n * n, 3);
    let b = trits(n * n, 5);
    let macs = (n as f64) * (n as f64) * (n as f64);

    let packed_a = pack_rows(n, n, &a).expect("合法");
    let packed_b = pack_cols(n, n, &b).expect("合法");
    let threads = trit_gemm::auto_threads(n, n, n);

    let (naive_time, naive_out) = timed(|| gemm_naive(n, n, n, &a, &b).expect("合法"));
    let (single_time, single_out) =
        timed(|| gemm_packed_threads(&packed_a, &packed_b, 1).expect("合法"));
    let (multi_time, multi_out) =
        timed(|| gemm_packed_threads(&packed_a, &packed_b, threads).expect("合法"));
    if naive_out != single_out || naive_out != multi_out {
        println!("FAIL 三种实现对不上，读数不可信");
        std::process::exit(1);
    }

    println!("n={n}  线程={threads}  乘法数={:.2} G", macs / 1e9);
    print_row("标量三重循环", naive_time, macs);
    print_row("位并行 1 线程", single_time, macs);
    print_row("位并行 N 线程", multi_time, macs);
    println!(
        "加速比：1T {:.1}×，NT {:.1}×",
        naive_time.as_secs_f64() / single_time.as_secs_f64(),
        naive_time.as_secs_f64() / multi_time.as_secs_f64()
    );
}

fn print_row(label: &str, time: Duration, macs: f64) {
    let seconds = time.as_secs_f64();
    println!(
        "{label:<14} {:>9.3} ms   {:>6.2} ns/MAC   {:>7.3} G MAC/s",
        seconds * 1e3,
        seconds * 1e9 / macs,
        macs / seconds / 1e9
    );
}

fn sweep(n: usize) {
    let a = trits(n * n, 3);
    let b = trits(n * n, 5);
    let packed_a = pack_rows(n, n, &a).expect("合法");
    let packed_b = pack_cols(n, n, &b).expect("合法");
    let (base, expected) = timed(|| gemm_packed_threads(&packed_a, &packed_b, 1).expect("合法"));
    println!("n={n}  1 线程 {:.3} ms", base.as_secs_f64() * 1e3);
    for threads in [2, 3, 4, 6, 8, 12, 16, 24, 32] {
        if threads > n {
            continue;
        }
        let (time, out) =
            timed(|| gemm_packed_threads(&packed_a, &packed_b, threads).expect("合法"));
        assert_eq!(out, expected, "线程数改变结果");
        println!(
            "threads={threads:<3} {:>8.3} ms  {:>5.1}×",
            time.as_secs_f64() * 1e3,
            base.as_secs_f64() / time.as_secs_f64()
        );
    }
}

fn timed<T>(mut body: impl FnMut() -> T) -> (Duration, T) {
    let mut best = Duration::from_secs(u64::MAX);
    let mut value = body();
    for _ in 0..3 {
        let start = Instant::now();
        value = black_box(body());
        best = best.min(start.elapsed());
    }
    (best, value)
}

fn trits(count: usize, seed: u64) -> Vec<i8> {
    let mut state = seed | 1;
    (0..count)
        .map(|_| {
            state ^= state << 13;
            state ^= state >> 7;
            state ^= state << 17;
            match state % 3 {
                0 => -1,
                1 => 0,
                _ => 1,
            }
        })
        .collect()
}
