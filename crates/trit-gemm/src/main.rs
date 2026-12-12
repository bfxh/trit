//! `trit-gemm` 命令行：`bench` 打吞吐、`sweep` 扫线程、`check` 做一次自检。
//!
//! 读数口径与 `f32` 基线见 [`trit_gemm::report`]：`ns/MAC` = 墙钟时间 ÷ (`m·n·k`)，
//! 三值的加速比以本 crate 的标量三重循环为基线，`f32` 两行只回答「值不值」。

use trit_gemm::{gemm, gemm_naive, report};

fn main() {
    let mut args = std::env::args().skip(1);
    match args.next().as_deref() {
        Some("bench") => report::bench(size(&mut args, 256)),
        Some("sweep") => report::sweep(size(&mut args, 512)),
        Some("check") | None => check(),
        Some(other) => {
            eprintln!("未知子命令 {other}：只支持 `bench [n]`、`sweep [n]` 与 `check`");
            std::process::exit(2);
        }
    }
}

fn size(args: &mut impl Iterator<Item = String>, fallback: usize) -> usize {
    args.next()
        .and_then(|value| value.parse::<usize>().ok())
        .unwrap_or(fallback)
}

fn check() {
    let (m, n, k) = (5, 7, 130);
    let a = report::trits(m * k, 7);
    let b = report::trits(k * n, 11);
    let fast = gemm(m, n, k, &a, &b).expect("合法");
    let slow = gemm_naive(m, n, k, &a, &b).expect("合法");
    if fast == slow {
        println!("OK 位并行 = 标量：{m}×{n}×{k}，{} 个输出", fast.len());
    } else {
        println!("FAIL 位并行与标量不一致");
        std::process::exit(1);
    }
}
