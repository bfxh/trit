//! P/E 核绑核与线程池诊断（Windows）。
//!
//! 模式：
//!   single —— 逐逻辑核绑线程，测 imul 链频率与单线程 mask/tryte 速率
//!   bench  —— 把整个进程绑到指定 CPU 集合，再跑 measure_rounds
//!   pool   —— 直接构造 Pool，量 run 的派发开销与「定工作量」下的最慢核效应

#[cfg(any(windows, test))]
fn parse_cpus(s: &str) -> Vec<usize> {
    s.split(',')
        .filter(|x| !x.is_empty())
        .map(|x| x.parse::<usize>().expect("cpu 编号"))
        .collect()
}

#[cfg(any(windows, test))]
fn mask_of(cpus: &[usize]) -> usize {
    cpus.iter().fold(0usize, |m, &c| m | (1usize << c))
}

#[cfg(windows)]
mod win {
    use std::hint::black_box;
    use std::time::Instant;

    use trit_ops::bench::{format_table, measure_rounds, ternary_weights};
    use trit_ops::gemv::{Kernel, TernaryMatrix, TryteMatrix};
    use trit_ops::pool::{self, Pool};

    use super::{arg, mask_of, parse_cpus};

    #[repr(C)]
    #[derive(Clone, Copy, Default)]
    struct FileTime {
        lo: u32,
        hi: u32,
    }

    #[link(name = "kernel32")]
    unsafe extern "system" {
        fn SetProcessAffinityMask(h_process: *mut core::ffi::c_void, mask: usize) -> i32;
        fn SetThreadAffinityMask(h_thread: *mut core::ffi::c_void, mask: usize) -> usize;
        fn SetPriorityClass(h_process: *mut core::ffi::c_void, class: u32) -> i32;
        fn GetCurrentThread() -> *mut core::ffi::c_void;
        fn GetCurrentProcess() -> *mut core::ffi::c_void;
        fn GetProcessTimes(
            h_process: *mut core::ffi::c_void,
            creation: *mut FileTime,
            exit: *mut FileTime,
            kernel: *mut FileTime,
            user: *mut FileTime,
        ) -> i32;
    }

    fn ft(v: FileTime) -> u64 {
        ((v.hi as u64) << 32) | v.lo as u64
    }

    fn cpu_time_s() -> f64 {
        let mut creation = FileTime::default();
        let mut exit = FileTime::default();
        let mut kernel = FileTime::default();
        let mut user = FileTime::default();
        unsafe {
            GetProcessTimes(
                GetCurrentProcess(),
                &mut creation,
                &mut exit,
                &mut kernel,
                &mut user,
            );
        }
        (ft(kernel) + ft(user)) as f64 / 1e7
    }

    fn imul_chain_secs(n: u64) -> f64 {
        let t = Instant::now();
        unsafe {
            core::arch::asm!(
                "2:",
                "imul {x}, {m}",
                "dec {n}",
                "jnz 2b",
                x = inout(reg) 3u64 => _,
                m = in(reg) 0x9E37_79B9_7F4A_7C15u64,
                n = inout(reg) n => _,
                options(nostack),
            );
        }
        t.elapsed().as_secs_f64()
    }

    fn mode_single(cpus: &[usize], rows: usize, cols: usize, iters: usize, n_chain: u64) {
        pool::set_threads(1);
        let trits = ternary_weights(rows, cols, 0x9E37_79B9_7F4A_7C15);
        let x: Vec<f32> = (0..cols)
            .map(|i| ((i % 29) as f32 - 14.0) * 0.031)
            .collect();
        let rail = TernaryMatrix::from_rows(&trits, cols);
        let trytes = TryteMatrix::from_rows(&trits, cols);
        let mut out = vec![0.0f32; rows];
        println!("cpu,ghz,mask_gmac_s,tryte_gmac_s,iters");
        for &c in cpus {
            let ok = unsafe { SetThreadAffinityMask(GetCurrentThread(), 1usize << c) };
            assert!(ok != 0, "pin cpu {c} 失败");
            imul_chain_secs(n_chain);
            let ghz = 3.0 * n_chain as f64 / imul_chain_secs(n_chain) / 1e9;
            for _ in 0..iters {
                rail.gemv(&x, &mut out, Kernel::Mask);
            }
            let t = Instant::now();
            for _ in 0..iters {
                rail.gemv(&x, &mut out, Kernel::Mask);
            }
            let mask_gs = (rows * cols) as f64 * iters as f64 / t.elapsed().as_secs_f64() / 1e9;
            for _ in 0..iters {
                trytes.gemv(&x, &mut out);
            }
            let t = Instant::now();
            for _ in 0..iters {
                trytes.gemv(&x, &mut out);
            }
            let tryte_gs = (rows * cols) as f64 * iters as f64 / t.elapsed().as_secs_f64() / 1e9;
            println!("{c},{ghz:.3},{mask_gs:.2},{tryte_gs:.2},{iters}");
        }
    }

    fn mode_bench(
        cpus: &[usize],
        threads: usize,
        rows: usize,
        cols: usize,
        iters: usize,
        rounds: usize,
    ) {
        let mask = mask_of(cpus);
        assert!(unsafe { SetProcessAffinityMask(GetCurrentProcess(), mask) } != 0);
        pool::set_threads(threads);
        println!(
            "### cpus={:?} threads={threads} rows={rows} cols={cols}",
            cpus
        );
        let c0 = cpu_time_s();
        let t0 = Instant::now();
        let med = measure_rounds(rows, cols, iters, rounds, |_, _| {});
        let wall = t0.elapsed().as_secs_f64();
        let cpu = cpu_time_s() - c0;
        println!("wall_s={wall:.3} cpu_s={cpu:.3} cpu/wall={:.2}", cpu / wall);
        print!("{}", format_table(&med));
    }

    fn mode_pool(cpus: &[usize], threads: usize, rounds: usize, work_iters: u64) {
        let mask = mask_of(cpus);
        assert!(unsafe { SetProcessAffinityMask(GetCurrentProcess(), mask) } != 0);
        let pool = Pool::new(threads);
        for _ in 0..100 {
            pool.run(|_| {});
        }
        let n = 2000usize;
        let t = Instant::now();
        for _ in 0..n {
            pool.run(|_| {});
        }
        let empty_ns = t.elapsed().as_secs_f64() * 1e9 / n as f64;
        let m: u64 = black_box(0x9E37_79B9_7F4A_7C15);
        let one = move |k: usize| {
            let mut x = 3u64 ^ k as u64;
            for i in 0..work_iters {
                x = x.wrapping_mul(m ^ i);
            }
            black_box(x);
        };
        pool.run(one);
        let mut samples = Vec::with_capacity(rounds);
        for _ in 0..rounds {
            let t = Instant::now();
            pool.run(one);
            samples.push(t.elapsed().as_secs_f64());
        }
        samples.sort_by(f64::total_cmp);
        println!(
            "pool threads={threads} cpus={:?} empty_run_ns={empty_ns:.1} fixed_work_ns={:.3}..{:.3} (median {:.3})",
            cpus,
            samples[0] * 1e9,
            samples[samples.len() - 1] * 1e9,
            samples[samples.len() / 2] * 1e9
        );
    }

    pub(super) fn run(args: &[String]) {
        let mode = arg(args, "--mode").unwrap_or_else(|| "single".into());
        let cpus = parse_cpus(&arg(args, "--cpus").unwrap_or_else(|| "0".into()));
        let rows: usize = arg(args, "--rows")
            .and_then(|v| v.parse().ok())
            .unwrap_or(8192);
        let cols: usize = arg(args, "--cols")
            .and_then(|v| v.parse().ok())
            .unwrap_or(1024);
        let iters: usize = arg(args, "--iters")
            .and_then(|v| v.parse().ok())
            .unwrap_or(20);
        let rounds: usize = arg(args, "--rounds")
            .and_then(|v| v.parse().ok())
            .unwrap_or(3);
        let threads: usize = arg(args, "--threads")
            .and_then(|v| v.parse().ok())
            .unwrap_or(cpus.len());
        let n_chain: u64 = arg(args, "--n-chain")
            .and_then(|v| v.parse().ok())
            .unwrap_or(50_000_000);
        let work: u64 = arg(args, "--work")
            .and_then(|v| v.parse().ok())
            .unwrap_or(20_000_000);
        let prio = arg(args, "--prio").unwrap_or_else(|| "normal".into());
        if prio != "normal" {
            let class = match prio.as_str() {
                "above" => 0x8000u32,
                "high" => 0x0080u32,
                "realtime" => 0x0100u32,
                other => panic!("未知 --prio: {other}"),
            };
            let ok = unsafe { SetPriorityClass(GetCurrentProcess(), class) };
            assert!(ok != 0, "SetPriorityClass 失败");
        }
        match mode.as_str() {
            "single" => mode_single(&cpus, rows, cols, iters, n_chain),
            "bench" => mode_bench(&cpus, threads, rows, cols, iters, rounds),
            "pool" => mode_pool(&cpus, threads, rounds, work),
            other => panic!("未知 mode: {other}"),
        }
    }
}

#[cfg(windows)]
fn arg(args: &[String], key: &str) -> Option<String> {
    args.iter()
        .position(|a| a == key)
        .and_then(|i| args.get(i + 1))
        .cloned()
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.iter().any(|a| a == "--help") {
        println!(
            "bench_affinity --mode single|bench|pool [--cpus 0,1,10] [--threads N] [--rows R] [--cols C] [--iters N] [--rounds N] [--prio normal|above|high|realtime] [--n-chain N] [--work N]"
        );
        return;
    }
    #[cfg(windows)]
    win::run(&args);
    #[cfg(not(windows))]
    {
        let _ = args;
        eprintln!("bench_affinity 仅支持 Windows（SetProcessAffinityMask / SetPriorityClass）");
        std::process::exit(2);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parse_cpus_ignores_empty_and_parses_numbers() {
        assert_eq!(parse_cpus("0,1,10,23"), vec![0, 1, 10, 23]);
        assert!(parse_cpus("").is_empty());
    }

    #[test]
    fn mask_of_sets_one_bit_per_cpu() {
        assert_eq!(mask_of(&[0, 1, 10]), (1 << 0) | (1 << 1) | (1 << 10));
        assert_eq!(mask_of(&[]), 0);
    }
}
